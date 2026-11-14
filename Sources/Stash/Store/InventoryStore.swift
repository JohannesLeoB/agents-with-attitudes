import Foundation
import SwiftData
import AppKit

@MainActor
enum InventoryStore {
    struct ImportSummary {
        var itemsAdded = 0
        var itemsUpdated = 0
        var relationsAdded = 0
        var imagesCopied = 0
        var extrasUpdated = 0
        var skipped = 0
        var projectsAdded = 0
        var projectLines = 0

        var text: String {
            var parts: [String] = []
            if itemsAdded + itemsUpdated > 0 { parts.append("Artikel: \(itemsAdded) neu, \(itemsUpdated) aktualisiert") }
            if relationsAdded > 0 { parts.append("Beziehungen: \(relationsAdded) neu") }
            if extrasUpdated > 0 { parts.append("Status, Mindest- und Sollbestand: \(extrasUpdated) Zeilen") }
            if imagesCopied > 0 { parts.append("Bilder: \(imagesCopied)") }
            if projectLines > 0 { parts.append("Projektzeilen: \(projectLines)" + (projectsAdded > 0 ? ", \(projectsAdded) neue Projekte" : "")) }
            if skipped > 0 { parts.append("\(skipped) Zeilen übersprungen") }
            return parts.isEmpty ? "Nichts importiert." : parts.joined(separator: "\n")
        }
    }

    enum ImportError: LocalizedError {
        case unreadable(String)
        var errorDescription: String? {
            switch self { case .unreadable(let name): "Die Datei „\(name)“ konnte nicht gelesen werden." }
        }
    }

    private static let seededKey = StashSettings.Key.didSeedStartData.name

    static func seedIfNeeded(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: seededKey) else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Item>())) ?? 0
        guard existing == 0, let seed = AppPaths.seedDir else { return }

        var summary = ImportSummary()
        if let text = try? String(contentsOf: seed.appendingPathComponent("inventar_master_v2.csv"), encoding: .utf8) {
            importItems(CSV.parseRecords(text), into: context, summary: &summary)
        }
        if let text = try? String(contentsOf: seed.appendingPathComponent("inventar_beziehungen.csv"), encoding: .utf8) {
            importRelations(CSV.parseRecords(text), into: context, summary: &summary)
        }
        let imagesDir = seed.appendingPathComponent("Images", isDirectory: true)
        if let files = try? FileManager.default.contentsOfDirectory(at: imagesDir, includingPropertiesForKeys: nil) {
            for file in files where file.pathExtension.lowercased() == "png" {
                if (try? ImageStore.importImage(from: file)) != nil { summary.imagesCopied += 1 }
            }
        }
        do {
            try context.save()
            UserDefaults.standard.set(true, forKey: seededKey)
        } catch {
            DiagnosticsRelay.shared.record(.error, "seed", code: DiagnosticsRelay.code(for: error))
            DiagnosticsRelay.shared.reportSaveFailure(error)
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
        case "json":
            guard let data = try? Data(contentsOf: url),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            else { throw ImportError.unreadable(url.lastPathComponent) }
            return .items(object.map { entry in
                entry.mapValues { value -> String in
                    if value is NSNull { return "" }
                    if let string = value as? String { return string }
                    return "\(value)"
                }
            })
        case "csv", "txt":
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                throw ImportError.unreadable(url.lastPathComponent)
            }
            let rows = CSV.parseRecords(text)
            if ProjectImportDetect.matches(rows) { return .projects(rows) }
            if rows.first?["Pos_A"] != nil { return .relations(rows) }
            if rows.first?["Mindestbestand"] != nil, rows.first?["Status"] != nil, rows.first?["Artikelbezeichnung"] == nil { return .extras(rows) }
            return .items(rows)
        default:
            return .unsupported
        }
    }

    static func preview(_ urls: [URL], existingPositions: Set<Int>, existingRelations: Set<String>, scratch: URL = FileManager.default.temporaryDirectory) throws -> ImportSummary {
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

    static func importFiles(_ urls: [URL], into context: ModelContext, scratch: URL = FileManager.default.temporaryDirectory) throws -> ImportSummary {
        let expanded = try ZipImport.expand(urls, in: scratch)
        defer { expanded.cleanup() }
        let urls = expanded.urls
        var summary = ImportSummary()
        summary.skipped += expanded.skipped

        for url in urls.sorted(by: { rank($0) < rank($1) }) {
            switch try parse(url) {
            case .image:
                if (try? ImageStore.importImage(from: url)) != nil { summary.imagesCopied += 1 }
            case .items(let rows): importItems(rows, into: context, summary: &summary)
            case .relations(let rows): importRelations(rows, into: context, summary: &summary)
            case .extras(let rows): importExtras(rows, into: context, summary: &summary)
            case .projects(let rows):
                try context.save()
                let outcome = try ProjectImport.apply(rows, into: context)
                summary.projectsAdded += outcome.projectsAdded
                summary.projectLines += outcome.linesAdded + outcome.linesMerged
                summary.skipped += outcome.skipped
            case .unsupported: summary.skipped += 1
            }
        }
        try context.save()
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

    static func importExtras(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) {
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let byPosition = Dictionary(uniqueKeysWithValues: existing.map { ($0.position, $0) })
        for row in rows {
            guard let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)), let item = byPosition[position] else {
                summary.skipped += 1
                continue
            }
            if let status = ItemStatus(rawValue: (row["Status"] ?? "").trimmingCharacters(in: .whitespaces)) { item.status = status }
            if let minimum = Int((row["Mindestbestand"] ?? "").trimmingCharacters(in: .whitespaces)) { item.minQuantity = max(0, minimum) }
            if let target = Int((row["Sollbestand"] ?? "").trimmingCharacters(in: .whitespaces)) { item.targetQuantity = max(0, target) }
            item.extraImages = (row["Weitere_Bilder"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            summary.extrasUpdated += 1
        }
    }

    static func importRows(_ rows: [[String: String]], into context: ModelContext) throws -> ImportSummary {
        var summary = ImportSummary()
        importItems(rows, into: context, summary: &summary)
        try context.save()
        return summary
    }

    static func importItems(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) {
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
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
                    context.insert(StockEntry(itemPosition: position, who: "Import", text: "Menge durch Import geändert",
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
    }

    static func importRelations(_ rows: [[String: String]], into context: ModelContext, summary: inout ImportSummary) {
        let existing = (try? context.fetch(FetchDescriptor<Relation>())) ?? []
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
    }

    static func export(to folder: URL, items: [Item], relations: [Relation], projects: [Project] = [], projectLines: [ProjectLine] = [],
                       includeImages: Bool) throws -> Int {
        let sortedItems = items.sorted { $0.position < $1.position }
        let extraColumns = Item.extraColumns(of: sortedItems)
        try CSV.serialize(header: Item.columns + extraColumns,
                          rows: sortedItems.map { item in item.exportValues + extraColumns.map { item.extraFields[$0] ?? "" } })
            .write(to: folder.appendingPathComponent("inventar_master_v2.csv"))
        try jsonData(for: sortedItems, extraColumns: extraColumns).write(to: folder.appendingPathComponent("inventar_master_v2.json"))

        let relationRows = relations
            .sorted { ($0.positionA, $0.positionB) < ($1.positionA, $1.positionB) }
            .map { [String($0.positionA), $0.kindRaw, String($0.positionB), $0.note] }
        try CSV.serialize(header: ["Pos_A", "Beziehung", "Pos_B", "Anmerkung"], rows: relationRows)
            .write(to: folder.appendingPathComponent("inventar_beziehungen.csv"))

        try CSV.serialize(header: ["Pos", "Status", "Mindestbestand", "Sollbestand", "Weitere_Bilder"],
                          rows: sortedItems.map { [String($0.position), $0.statusRaw, String($0.minQuantity), String($0.targetQuantity), $0.extraImages] })
            .write(to: folder.appendingPathComponent("inventar_zusatz.csv"))

        if !projects.isEmpty {
            try CSV.serialize(header: ProjectImport.header, rows: ProjectImport.rows(projects: projects, lines: projectLines))
                .write(to: folder.appendingPathComponent("inventar_projekte.csv"))
        }

        var copied = 0
        if includeImages {
            for item in sortedItems {
                for name in ([item.imageFile] + item.extraImageList) where !name.isEmpty {
                    let source = AppPaths.imagesDir.appendingPathComponent(name)
                    guard FileManager.default.fileExists(atPath: source.path) else { continue }
                    let target = folder.appendingPathComponent(name)
                    try? FileManager.default.removeItem(at: target)
                    try FileManager.default.copyItem(at: source, to: target)
                    copied += 1
                }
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
