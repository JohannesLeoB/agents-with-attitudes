import Foundation
import SwiftData

@MainActor
public enum SourceImportStore {
    public static func write(_ inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, into context: ModelContext,
                      images folder: URL, attachments: URL, origin: OriginStamp? = nil) -> SourceResult? {
        var result = SourceResult()
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        var used = Set(existing.map(\.position))
        var next = (used.max() ?? 0) + 1
        let images = Dictionary(inventory.images.map { ($0.lastPathComponent.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let documents = Dictionary(inventory.documents.map { ($0.lastPathComponent.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let numbered = numberedImages(images)
        var assigned: [Int: Int] = [:]
        var extras = Set<String>()
        var imageNames = Set<String>()
        for (index, row) in table.rows.enumerated() {
            var position: Int?
            var wanted: Int?
            if let column = mapping.column(for: .number), let source = Int(row[column] ?? ""), source > 0 {
                wanted = source
                if !used.contains(source) { position = source }
            }
            let number = position ?? next
            while used.contains(next) || next == number { next += 1 }
            used.insert(number)
            if let wanted, assigned[wanted] == nil { assigned[wanted] = number }
            let item = Item(position: number)
            item.status = .active
            item.clearDefaults()
            var fields = fill(item, row: row, mapping: mapping, columns: table.columns)
            extras.formUnion(fields.keys)
            let wantedPictures = pictures(for: item, row: row, mapping: mapping, images: images, numbered: numbered)
            let stored = wantedPictures.found.compactMap { try? store(picture: $0, into: folder, taken: &imageNames) }
            if let first = stored.first {
                item.imageFile = first
                item.extraImageList = Array(stored.dropFirst())
                result.images += stored.count
            }
            if stored.count < wantedPictures.asked, let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
                fields[column] = value
                extras.insert(column)
                item.extraFields = fields
            }
            if let origin {
                item.sourceKey = table.key(at: index)
                item.originJSON = OriginEngine.encode(OriginEngine.stamp(origin, key: item.sourceKey, row: row, mapping: mapping, previous: nil))
            }
            context.insert(item)
            result.unstored += attach(row: row, to: item.position, documents: documents, folder: attachments, context: context)
            result.positions.append(number)
            result.entries += 1
        }
        if mapping.column(for: .number) != nil {
            for relations in inventory.tables where relations.isRelations {
                var summary = InventoryStore.ImportSummary()
                InventoryStore.importRelations(translated(relations.rows, assigned), into: context, summary: &summary)
                result.relations += summary.relationsAdded
            }
        }
        result.extras = extras.sorted()
        guard context.saveLogged() else { return nil }
        return result
    }

    @discardableResult
    public static func fill(_ item: Item, row: [String: String], mapping: SourceMapping, columns: [String]? = nil) -> [String: String] {
        let roles = Dictionary(mapping.columns.map { ($0.name, $0.role) }, uniquingKeysWith: { first, _ in first })
        let names = columns ?? mapping.columns.map(\.name)
        let ordered = names.filter { roles[$0] != .counted } + names.filter { roles[$0] == .counted }
        var fields: [String: String] = [:]
        for column in ordered {
            guard let value = row[column], !value.isEmpty else { continue }
            let role = roles[column] ?? .extra
            if role == .extra || apply(role, value, to: item) { fields[column] = value }
        }
        if !fields.isEmpty { item.extraFields = fields }
        if item.name.isEmpty { item.name = StashText.string("stash.item.entry", String(item.position)) }
        return fields
    }

    public static func store(picture: URL, into folder: URL, taken: inout Set<String>) throws -> String {
        if picture.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL {
            taken.insert(picture.lastPathComponent.lowercased())
            return picture.lastPathComponent
        }
        return try ImageStore(folder: folder).importImage(from: picture, named: freeImageName(picture.lastPathComponent, taken: &taken, in: folder))
    }

    @discardableResult
    public static func attach(row: [String: String], to position: Int, documents: [String: URL], folder: URL, context: ModelContext) -> [String] {
        guard !documents.isEmpty else { return [] }
        let names = row.values.flatMap(fileNames).filter { documents[$0.lowercased()] != nil }
        guard !names.isEmpty else { return [] }
        let known = Set(((try? context.fetch(FetchDescriptor<Attachment>(predicate: #Predicate { $0.itemPosition == position }))) ?? []).map(\.title))
        var unstored: [String] = []
        for name in names where !known.contains(title(of: name)) {
            guard let source = documents[name.lowercased()], let stored = try? store(document: source, into: folder) else {
                unstored.append(name)
                continue
            }
            context.insert(Attachment(itemPosition: position, filename: stored, title: title(of: name)))
        }
        return unstored
    }

    public nonisolated static func fileNames(_ value: String) -> [String] {
        value.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    public static func title(of name: String) -> String {
        guard name.hasPrefix("at_") else { return name }
        let parts = name.split(separator: "_", maxSplits: 2, omittingEmptySubsequences: false)
        return parts.count == 3 && !parts[2].isEmpty ? String(parts[2]) : name
    }

    public static func store(document: URL, into folder: URL) throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if document.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL { return document.lastPathComponent }
        let name = document.lastPathComponent
        if name.hasPrefix("at_"), FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path) { return name }
        var taken = Set<String>()
        let free = freeImageName(name, taken: &taken, in: folder)
        try FileManager.default.copyItem(at: document, to: folder.appendingPathComponent(free))
        return free
    }

    public static func translated(_ rows: [[String: String]], _ assigned: [Int: Int]) -> [[String: String]] {
        rows.compactMap { row in
            guard let a = Int((row["Pos_A"] ?? "").trimmingCharacters(in: .whitespaces)),
                  let b = Int((row["Pos_B"] ?? "").trimmingCharacters(in: .whitespaces)),
                  let newA = assigned[a], let newB = assigned[b] else { return nil }
            var copy = row
            copy["Pos_A"] = String(newA)
            copy["Pos_B"] = String(newB)
            return copy
        }
    }

    public static func freeImageName(_ original: String, taken: inout Set<String>, in folder: URL) -> String {
        let blocked = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
        var base = original.components(separatedBy: blocked).joined(separator: "_").trimmingCharacters(in: .whitespaces)
        while base.hasPrefix(".") { base.removeFirst() }
        if base.isEmpty { base = "bild" }
        let stem = (base as NSString).deletingPathExtension
        let ext = (base as NSString).pathExtension
        var candidate = base
        var number = 2
        while taken.contains(candidate.lowercased()) || FileManager.default.fileExists(atPath: folder.appendingPathComponent(candidate).path) {
            candidate = ext.isEmpty ? "\(stem)-\(number)" : "\(stem)-\(number).\(ext)"
            number += 1
        }
        taken.insert(candidate.lowercased())
        return candidate
    }

    public static func numberedImages(_ images: [String: URL]) -> [Int: URL] {
        var found: [Int: URL] = [:]
        for name in images.keys.sorted() where name.hasPrefix("pos_") {
            let digits = name.dropFirst(4).prefix { $0.isASCII && $0.isNumber }
            guard !digits.isEmpty else { continue }
            let rest = name.dropFirst(4 + digits.count)
            guard rest.hasPrefix("_") || rest.hasPrefix(".") else { continue }
            if let key = Int(digits), found[key] == nil { found[key] = images[name] }
        }
        return found
    }

    public static func pictures(for item: Item, row: [String: String], mapping: SourceMapping, images: [String: URL], numbered: [Int: URL]) -> (found: [URL], asked: Int) {
        if let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
            let names = value.contains("|") ? fileNames(value) : [value]
            return (names.compactMap { images[($0 as NSString).lastPathComponent.lowercased()] }, names.count)
        }
        return (numbered[item.position].map { [$0] } ?? [], 0)
    }

    @discardableResult
    public static func apply(_ role: SourceRole, _ value: String, to item: Item) -> Bool {
        let measured = NumberText.leading(value)
        let number = measured?.value
        let estimate = measured?.estimate ?? false
        switch role {
        case .title: item.name = value
        case .number, .extra, .skip: break
        case .quantity:
            let count = number.flatMap(NumberText.count)
            item.quantity = count ?? 1
            if count != nil, estimate { item.quantityConfirmed = "Nein (\(value))" }
            return count == nil
        case .unit: item.unit = value
        case .group: item.mainCategory = value
        case .subgroup: item.subcategory = value
        case .place: item.container = value
        case .maker: item.manufacturer = value
        case .model: item.modelType = value
        case .makerNumber: item.manufacturerNumber = value
        case .barcode: item.ean = value
        case .link: item.productLink = value
        case .datasheet: item.datasheetLink = value
        case .image: break
        case .photoSource: item.photoSource = value
        case .symbol: item.sfSymbol = value
        case .referenceLink: item.referenceLink = value
        case .minimum:
            let count = number.flatMap(NumberText.count)
            item.minQuantity = count ?? 0
            return count == nil
        case .tags: item.tags = value
        case .condition: item.condition = value
        case .confidence: item.confidence = value
        case .counted: item.quantityConfirmed = value
        case .voltage: item.voltageV = number
        case .current: item.currentA = number
        case .pitch: item.pitchMM = number
        case .width: item.widthMM = number
        case .height: item.heightMM = number
        case .depth: item.depthMM = number
        case .length: item.lengthMM = number
        case .electrical: item.electricalParameters = value
        case .dimensions: item.dimensionsNote = value
        }
        switch role {
        case .voltage, .current, .pitch, .width, .height, .depth, .length: return number == nil || estimate
        default: return false
        }
    }

    public static func loadProfile(_ dataset: Dataset, root: URL) throws -> SourceMapping? {
        let file = StashSpace.folders(for: dataset, in: root).profile
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        do {
            return try JSONDecoder().decode(SourceMapping.self, from: Data(contentsOf: file))
        } catch {
            throw SourceFailure.unreadable(file.lastPathComponent)
        }
    }

    public static func saveProfile(_ mapping: SourceMapping, dataset: Dataset, root: URL) throws {
        let file = StashSpace.folders(for: dataset, in: root).profile
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(mapping).write(to: file, options: .atomic)
    }
}
