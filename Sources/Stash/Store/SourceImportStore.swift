import Foundation
import SwiftData

@MainActor
enum SourceImportStore {
    static func write(_ inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, into context: ModelContext) -> SourceResult {
        var result = SourceResult()
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        var used = Set(existing.map(\.position))
        var next = (used.max() ?? 0) + 1
        let images = Dictionary(inventory.images.map { ($0.lastPathComponent.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let roles = Dictionary(mapping.columns.map { ($0.name, $0.role) }, uniquingKeysWith: { first, _ in first })
        var extras = Set<String>()
        for row in table.rows {
            var position: Int?
            if let column = mapping.column(for: .number), let wanted = Int(row[column] ?? ""), wanted > 0, !used.contains(wanted) {
                position = wanted
            }
            let number = position ?? next
            while used.contains(next) || next == number { next += 1 }
            used.insert(number)
            let item = Item(position: number)
            item.status = .active
            var fields: [String: String] = [:]
            for (column, value) in row where !value.isEmpty {
                let role = roles[column] ?? .extra
                if role == .extra {
                    fields[column] = value
                    extras.insert(column)
                } else {
                    apply(role, value, to: item)
                }
            }
            if !fields.isEmpty { item.extraFields = fields }
            if item.name.isEmpty { item.name = "Eintrag \(number)" }
            if let picture = picture(for: item, row: row, mapping: mapping, images: images),
               let stored = try? ImageStore.importImage(from: picture, preferredName: ImageStore.photoName(position: number, pathExtension: picture.pathExtension)) {
                item.imageFile = stored
                result.images += 1
            }
            context.insert(item)
            result.entries += 1
        }
        for relations in inventory.tables where relations.isRelations {
            var summary = InventoryStore.ImportSummary()
            InventoryStore.importRelations(relations.rows, into: context, summary: &summary)
            result.relations += summary.relationsAdded
        }
        result.extras = extras.sorted()
        context.saveLogged()
        return result
    }

    static func picture(for item: Item, row: [String: String], mapping: SourceMapping, images: [String: URL]) -> URL? {
        if let column = mapping.column(for: .image), let value = row[column], !value.isEmpty {
            return images[(value as NSString).lastPathComponent.lowercased()]
        }
        let prefix = String(format: "pos_%03d", item.position)
        return images.keys.sorted().first { $0.hasPrefix(prefix + "_") || $0.hasPrefix(prefix + ".") }.flatMap { images[$0] }
    }

    static func apply(_ role: SourceRole, _ value: String, to item: Item) {
        let number = NumberText.parse(value)
        switch role {
        case .title: item.name = StashText.clip(value, to: StashText.maxNameLength)
        case .number, .extra, .skip: break
        case .quantity: item.quantity = Int(number ?? 0)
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
        case .minimum: item.minQuantity = Int(number ?? 0)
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
