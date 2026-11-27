import Core
import Foundation
import SwiftData
import AppKit

@MainActor
public enum InventoryStore {
    public struct ImportSummary {
        public var itemsAdded = 0
        public var itemsUpdated = 0
        public var relationsAdded = 0
        public var imagesCopied = 0
        public var extrasUpdated = 0
        public var skipped = 0
        public var projectsAdded = 0
        public var projectLines = 0

        public var phrase: Phrase {
            var parts: [Phrase] = []
            if itemsAdded + itemsUpdated > 0 { parts.append(Phrase("stash.import.items", String(itemsAdded), String(itemsUpdated))) }
            if relationsAdded > 0 { parts.append(Phrase("stash.import.relations", String(relationsAdded))) }
            if extrasUpdated > 0 { parts.append(Phrase("stash.import.extras", count: extrasUpdated)) }
            if imagesCopied > 0 { parts.append(Phrase("stash.import.images", String(imagesCopied))) }
            if projectLines > 0 {
                parts.append(projectsAdded > 0 ? Phrase("stash.import.projectsNew", String(projectLines), String(projectsAdded))
                    : Phrase("stash.import.projects", String(projectLines)))
            }
            if skipped > 0 { parts.append(Phrase("stash.import.skipped", count: skipped)) }
            return parts.isEmpty ? Phrase("stash.import.nothing") : .joined(parts)
        }
    }

    private enum Parsed {
        case image
        case items([[String: String]])
        case relations([[String: String]])
        case extras([[String: String]])
        case projects([[String: String]])
        case unsupported
    }

    private static func parse(_ url: URL) throws -> Parsed {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "heic":
            return .image
        case "json" where url.lastPathComponent.lowercased() == SourceEngine.cassetteNote:
            return .unsupported
        case "json":
            guard let data = try? Data(contentsOf: url),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            else { throw StashError("stash.import.unreadable", url.lastPathComponent) }
            return .items(object.map { entry in
                entry.mapValues { value -> String in
                    if value is NSNull { return "" }
                    if let string = value as? String { return string }
                    return "\(value)"
                }
            })
        case "csv", "txt":
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                throw StashError("stash.import.unreadable", url.lastPathComponent)
            }
            let rows = CSV.parseRecords(text)
            if ProjectImportDetect.matches(rows) { return .projects(rows) }
            if rows.first?["Pos_A"] != nil { return .relations(rows) }
            if rows.first?["Mindestbestand"] != nil, rows.first?["Status"] != nil, rows.first?["Artikelbezeichnung"] == nil { return .extras(rows) }
            guard let first = rows.first, first["Pos"] != nil || first["Artikelbezeichnung"] != nil else { return .unsupported }
            return .items(rows)
        default:
            return .unsupported
        }
    }

    public static func preview(_ urls: [URL], existingPositions: Set<Int>, existingRelations: Set<String>, scratch: URL = FileManager.default.temporaryDirectory) throws -> ImportSummary {
        let expanded = try ZipImport.expand(urls, in: scratch)
        defer { expanded.cleanup() }
        let urls = expanded.urls
        var summary = ImportSummary()
        summary.skipped += expanded.skipped
        var known = existingPositions
        var relationKeys = existingRelations
        for url in urls.sorted(by: { rank($0) < rank($1) }) {
            switch try parse(url) {
            case .image: summary.imagesCopied += 1
            case .items(let rows):
                for row in rows {
                    guard let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)) else { summary.skipped += 1; continue }
                    if known.contains(position) { summary.itemsUpdated += 1 } else { summary.itemsAdded += 1; known.insert(position) }
                }
            case .relations(let rows):
                for row in rows {
                    guard let a = Int((row["Pos_A"] ?? "").trimmingCharacters(in: .whitespaces)),
                          let b = Int((row["Pos_B"] ?? "").trimmingCharacters(in: .whitespaces)),
                          let type = RelationType.parse(row["Beziehung"] ?? "")
                    else { summary.skipped += 1; continue }
                    if relationKeys.insert("\(a)|\(type.rawValue)|\(b)").inserted { summary.relationsAdded += 1 }
                }
            case .extras(let rows): summary.extrasUpdated += rows.count
            case .projects(let rows): summary.projectLines += rows.count
            case .unsupported: summary.skipped += 1
            }
        }
        return summary
    }

    public static func importFiles(_ urls: [URL], into context: ModelContext, images: ImageStore,
                                   scratch: URL = FileManager.default.temporaryDirectory) throws -> ImportSummary {
        let expanded = try ZipImport.expand(urls, in: scratch)
        defer { expanded.cleanup() }
        let urls = expanded.urls
        var summary = ImportSummary()
        summary.skipped += expanded.skipped

        let parsed = try urls.sorted(by: { rank($0) < rank($1) }).map { ($0, try parse($0)) }
        try context.change {
            for (url, content) in parsed {
                switch content {
                case .image:
                    if (try? images.importImage(from: url)) != nil { summary.imagesCopied += 1 }
                case .items(let rows):
                    guard importItems(rows, into: context, summary: &summary) else { throw SourceFailure.unapplied }
                case .relations(let rows):
                    guard importRelations(rows, into: context, summary: &summary) else { throw SourceFailure.unapplied }
                case .extras(let rows):
                    guard importExtras(rows, into: context, summary: &summary) else { throw SourceFailure.unapplied }
                case .projects(let rows):
                    try context.save()
                    let outcome = try ProjectImport.apply(rows, into: context)
                    summary.projectsAdded += outcome.projectsAdded
                    summary.projectLines += outcome.linesAdded + outcome.linesMerged
                    summary.skipped += outcome.skipped
                case .unsupported: summary.skipped += 1
                }
            }
        }
        return summary
    }

    private static func rank(_ url: URL) -> Int {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "heic": return 0
        case "json": return 1
        default:
            let name = url.lastPathComponent.lowercased()
            if name.contains("zusatz") { return 4 }
            if name.contains("projekt") { return 5 }
            return name.contains("beziehung") ? 3 : 2
        }
    }

    @discardableResult
    public static func importExtras(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) -> Bool {
        guard let existing = context.fetchLogged(FetchDescriptor<Item>(), "import.extras") else { return false }
        let byPosition = Dictionary(uniqueKeysWithValues: existing.map { ($0.position, $0) })
        for row in rows {
            guard let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)), let item = byPosition[position] else {
                summary.skipped += 1
                continue
            }
            if let status = ItemStatus(stored: (row["Status"] ?? "").trimmingCharacters(in: .whitespaces)) { item.status = status }
            if let minimum = Int((row["Mindestbestand"] ?? "").trimmingCharacters(in: .whitespaces)) { item.minQuantity = max(0, minimum) }
            if let target = Int((row["Sollbestand"] ?? "").trimmingCharacters(in: .whitespaces)) { item.targetQuantity = max(0, target) }
            item.extraImages = (row["Weitere_Bilder"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            summary.extrasUpdated += 1
        }
        return true
    }

    @discardableResult
    public static func importItems(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) -> Bool {
        guard let existing = context.fetchLogged(FetchDescriptor<Item>(), "import.items") else { return false }
        var byPosition = Dictionary(uniqueKeysWithValues: existing.map { ($0.position, $0) })
        for row in rows {
            guard let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)) else {
                summary.skipped += 1
                continue
            }
            if let item = byPosition[position] {
                let before = item.quantity
                item.update(from: row)
                if item.quantity != before {
                    context.insert(StockEntry(itemPosition: position, who: StashText.string("stash.history.import"), reason: .correction,
                                              text: StashText.string("stash.history.importChanged"),
                                              delta: item.quantity - before, after: item.quantity))
                }
                summary.itemsUpdated += 1
            } else {
                let item = Item(position: position)
                item.update(from: row)
                context.insert(item)
                byPosition[position] = item
                summary.itemsAdded += 1
            }
        }
        return true
    }

    @discardableResult
    public static func importRelations(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) -> Bool {
        guard let existing = context.fetchLogged(FetchDescriptor<Relation>(), "import.relations") else { return false }
        var keys = Set(existing.map { "\($0.positionA)|\($0.kindRaw)|\($0.positionB)" })
        for row in rows {
            guard let a = Int((row["Pos_A"] ?? "").trimmingCharacters(in: .whitespaces)),
                  let b = Int((row["Pos_B"] ?? "").trimmingCharacters(in: .whitespaces)),
                  let type = RelationType.parse(row["Beziehung"] ?? "")
            else { summary.skipped += 1; continue }
            let key = "\(a)|\(type.rawValue)|\(b)"
            guard keys.insert(key).inserted else { continue }
            context.insert(Relation(positionA: a, kind: type, positionB: b, note: (row["Anmerkung"] ?? "").trimmingCharacters(in: .whitespaces)))
            summary.relationsAdded += 1
        }
        return true
    }

    public static func export(to folder: URL, items: [Item], relations: [Relation], projects: [Project], projectLines: [ProjectLine],
                              images: ImageStore) throws -> Int {
        let sortedItems = items.sorted { $0.position < $1.position }
        let extraColumns = Item.extraColumns(of: sortedItems)
        try ItemExportEngine.csv(sortedItems).write(to: folder.appendingPathComponent("inventar_master_v2.csv"))
        try jsonData(for: sortedItems, extraColumns: extraColumns).write(to: folder.appendingPathComponent("inventar_master_v2.json"))

        let relationRows = relations
            .sorted { ($0.positionA, $0.positionB) < ($1.positionA, $1.positionB) }
            .map { [String($0.positionA), $0.kindRaw, String($0.positionB), $0.note] }
        try CSV.serialize(header: ["Pos_A", "Beziehung", "Pos_B", "Anmerkung"], rows: relationRows)
            .write(to: folder.appendingPathComponent("inventar_beziehungen.csv"))

        try CSV.serialize(header: ["Pos", "Status", "Mindestbestand", "Sollbestand", "Weitere_Bilder"],
                          rows: sortedItems.map { [String($0.position), $0.status.rawValue, String($0.minQuantity), String($0.targetQuantity), $0.extraImages] })
            .write(to: folder.appendingPathComponent("inventar_zusatz.csv"))

        if !projects.isEmpty {
            try CSV.serialize(header: ProjectImport.header, rows: ProjectImport.rows(projects: projects, lines: projectLines))
                .write(to: folder.appendingPathComponent("inventar_projekte.csv"))
        }

        var copied = 0
        for item in sortedItems {
            for name in ([item.imageFile] + item.extraImageList) where !name.isEmpty {
                let source = images.url(of: name)
                guard FileManager.default.fileExists(atPath: source.path) else { continue }
                let target = folder.appendingPathComponent(name)
                try? FileManager.default.removeItem(at: target)
                try FileManager.default.copyItem(at: source, to: target)
                copied += 1
            }
        }
        return copied
    }

    private static func jsonData(for items: [Item], extraColumns: [String]) throws -> Data {
        func quoted(_ string: String) throws -> String {
            let data = try JSONSerialization.data(withJSONObject: string, options: [.fragmentsAllowed])
            return String(decoding: data, as: UTF8.self)
        }
        let required: Set<String> = ["Pos", "Container", "Hauptkategorie", "Unterkategorie", "Artikelbezeichnung",
                                     "Menge", "Menge_gesichert", "Einheit", "Tags", "Zustand", "Konfidenz"]
        var objects: [String] = []
        for item in items {
            var members: [String] = []
            let pairs = Array(zip(Item.columns, item.exportValues)) + extraColumns.map { ($0, item.extraFields[$0] ?? "") }
            for (column, value) in pairs {
                let json: String
                if value.isEmpty && !required.contains(column) { json = "null" }
                else if Item.numericColumns.contains(column), !value.isEmpty { json = value }
                else { json = try quoted(value) }
                members.append("    \(try quoted(column)): \(json)")
            }
            objects.append("  {\n" + members.joined(separator: ",\n") + "\n  }")
        }
        return Data(("[\n" + objects.joined(separator: ",\n") + "\n]\n").utf8)
    }
}
