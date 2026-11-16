import Foundation
import SwiftData

@MainActor
enum SourceImportStore {
    static func write(_ inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, into context: ModelContext) -> SourceResult? {
        var result = SourceResult()
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        var used = Set(existing.map(\.position))
        var next = (used.max() ?? 0) + 1
        let images = Dictionary(inventory.images.map { ($0.lastPathComponent.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let numbered = numberedImages(images)
        let roles = Dictionary(mapping.columns.map { ($0.name, $0.role) }, uniquingKeysWith: { first, _ in first })
        let ordered = table.columns.filter { roles[$0] != .counted } + table.columns.filter { roles[$0] == .counted }
        var assigned: [Int: Int] = [:]
        var extras = Set<String>()
        var imageNames = Set<String>()
        for row in table.rows {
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
            var fields: [String: String] = [:]
            for column in ordered {
                guard let value = row[column], !value.isEmpty else { continue }
                let role = roles[column] ?? .extra
                if role == .extra || apply(role, value, to: item) {
                    fields[column] = value
                    extras.insert(column)
                }
            }
            if !fields.isEmpty { item.extraFields = fields }
            if item.name.isEmpty { item.name = "Eintrag \(number)" }
            if let picture = picture(for: item, row: row, mapping: mapping, images: images, numbered: numbered),
               let stored = try? ImageStore.importImage(from: picture, preferredName: freeImageName(picture.lastPathComponent, taken: &imageNames)) {
                item.imageFile = stored
                result.images += 1
            } else if let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
                fields[column] = value
                extras.insert(column)
                item.extraFields = fields
            }
            context.insert(item)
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

    static func translated(_ rows: [[String: String]], _ assigned: [Int: Int]) -> [[String: String]] {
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

    static func freeImageName(_ original: String, taken: inout Set<String>) -> String {
        let blocked = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
        var base = original.components(separatedBy: blocked).joined(separator: "_").trimmingCharacters(in: .whitespaces)
        while base.hasPrefix(".") { base.removeFirst() }
        if base.isEmpty { base = "bild" }
        let stem = (base as NSString).deletingPathExtension
        let ext = (base as NSString).pathExtension
        var candidate = base
        var number = 2
        while taken.contains(candidate.lowercased()) || FileManager.default.fileExists(atPath: ImageStore.folder.appendingPathComponent(candidate).path) {
            candidate = ext.isEmpty ? "\(stem)-\(number)" : "\(stem)-\(number).\(ext)"
            number += 1
        }
        taken.insert(candidate.lowercased())
        return candidate
    }

    static func numberedImages(_ images: [String: URL]) -> [Int: URL] {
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

    static func picture(for item: Item, row: [String: String], mapping: SourceMapping, images: [String: URL], numbered: [Int: URL]) -> URL? {
        if let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
            return images[(value as NSString).lastPathComponent.lowercased()]
        }
        return numbered[item.position]
    }

    @discardableResult
    static func apply(_ role: SourceRole, _ value: String, to item: Item) -> Bool {
        let measured = NumberText.leading(value)
        let number = measured?.value
        let estimate = measured?.estimate ?? false
        switch role {
        case .title: item.name = StashText.clip(value, to: StashText.maxNameLength)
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

    static func saveProfile(_ mapping: SourceMapping, dataset: StashDataset, root: URL = AppPaths.supportDir) {
        let folder = root.appendingPathComponent("Profile", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(mapping) else { return }
        try? data.write(to: folder.appendingPathComponent(dataset.id + ".json"), options: .atomic)
    }
}
