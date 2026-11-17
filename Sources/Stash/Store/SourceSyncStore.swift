import Foundation
import SwiftData

@MainActor
enum SourceSyncStore {
    static let keep = 20
    static let who = "Abgleich"

    static func folder(for dataset: StashDataset, in root: URL) -> URL { StashSpace.sync(for: dataset, in: root) }

    static func stand(in folder: URL) -> SyncStand {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("stand.json")),
              let stand = try? decoder.decode(SyncStand.self, from: data) else { return SyncStand() }
        return stand
    }

    @discardableResult
    static func save(_ stand: SyncStand, in folder: URL) -> Bool {
        let url = folder.appendingPathComponent("stand.json")
        guard BackupStore.protect(url, intact: { data in
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return (try? decoder.decode(SyncStand.self, from: data)) != nil
        }) else { return false }
        guard let data = try? encoder().encode(stand) else { return false }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    static func snapshots(in folder: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" && $0.lastPathComponent != "stand.json" && !$0.lastPathComponent.contains("-zurueck") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func apply(_ plan: SyncPlan, choices: SyncChoices, link: DatasetLink, images: URL, attachments: URL,
                      folder: URL, files: [String: URL], context: ModelContext, at: Date = Date()) -> SyncReceipt? {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        let byKey = Dictionary(plan.changes.map { ($0.position, $0.key) }, uniquingKeysWith: { first, _ in first })
        let gone = choices.archiveGone ? plan.gone.compactMap { byPosition[$0.position] } : []
        let touched = Set(byKey.keys).union(gone.map(\.position)).sorted().compactMap { byPosition[$0] }
        let summary = plan.summary
        var snapshot = SyncSnapshot(at: at, link: SyncSnapshot.Place(space: link.space, table: link.table), created: [],
                                    before: touched.map(before), summary: summary)
        let name = stampName(at, in: folder)
        let file = folder.appendingPathComponent(name)
        guard write(snapshot, to: file) else { return nil }
        let documents = Dictionary(files.values.filter { !isImage($0) }.map { ($0.lastPathComponent.lowercased(), $0) },
                                   uniquingKeysWith: { first, _ in first })
        let stamp = OriginStamp(src: link.source, at: at)
        let columns = Dictionary(plan.mapping.columns.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        for (position, key) in byKey {
            guard let item = byPosition[position], let row = plan.incoming[key] else { continue }
            let probe = OriginEngine.probe(row, mapping: plan.mapping, position: position)
            present(probe, images: images, column: plan.mapping.column(for: .image), row: row)
            let previous = OriginEngine.decode(item.originJSON)
            var kept = previous?.keptColumns ?? []
            let before = item.quantity
            for change in plan.changes where change.position == position {
                guard let column = columns[change.column] else { continue }
                if choices.keepLocal.contains(change.id) {
                    kept.insert(change.column)
                    continue
                }
                kept.remove(change.column)
                OriginEngine.adopt(column.role, column: column.name, from: probe, into: item, mapping: plan.mapping)
            }
            if item.quantity != before {
                context.insert(StockEntry(itemPosition: position, who: who, text: "Menge durch Abgleich geändert",
                                          delta: item.quantity - before, after: item.quantity))
            }
            SourceImportStore.attach(row: row, to: position, documents: documents, folder: attachments, context: context)
            item.originJSON = OriginEngine.encode(OriginEngine.stamp(stamp, key: key, row: row, mapping: plan.mapping,
                                                                     previous: previous, kept: kept))
        }
        for item in gone { item.status = .archived }
        if !plan.added.isEmpty {
            let table = SourceTable(name: link.tableName, columns: Array(Set(plan.added.flatMap(\.row.keys))).sorted(),
                                    rows: plan.added.map(\.row), keys: plan.added.map(\.key))
            let pictures = files.values.filter(isImage)
            let inventory = SourceInventory(name: link.tableName, tables: [table], images: Array(pictures), documents: Array(documents.values))
            let ordered = SourceTable(name: table.name, columns: plan.mapping.columns.map(\.name).filter { Set(table.columns).contains($0) },
                                      rows: table.rows, keys: table.keys)
            guard let result = SourceImportStore.write(inventory, table: ordered, mapping: plan.mapping, into: context,
                                                       images: images, attachments: attachments, origin: stamp) else {
                context.rollback()
                rename(file)
                return nil
            }
            snapshot.created = result.positions
            write(snapshot, to: file)
        }
        guard context.saveLogged("sync.apply") else {
            context.rollback()
            rename(file)
            return nil
        }
        prune(folder)
        return SyncReceipt(file: file, summary: summary, at: at)
    }

    @discardableResult
    static func undo(_ file: URL, context: ModelContext) -> Bool {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: file), let snapshot = try? decoder.decode(SyncSnapshot.self, from: data) else { return false }
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        let created = Set(snapshot.created)
        for item in items where created.contains(item.position) {
            let position = item.position
            for attachment in (try? context.fetch(FetchDescriptor<Attachment>(predicate: #Predicate { $0.itemPosition == position }))) ?? [] {
                context.delete(attachment)
            }
            context.delete(item)
        }
        for entry in snapshot.before {
            guard let item = byPosition[entry.pos] else { continue }
            let quantity = item.quantity
            var values = entry.values
            values.removeValue(forKey: "Pos")
            item.update(from: values)
            item.extraFields = entry.extra
            item.originJSON = entry.origin
            item.sourceKey = entry.sourceKey
            item.statusRaw = entry.status
            item.imageFile = entry.imageFile
            item.extraImages = entry.extraImages
            item.minQuantity = entry.minQuantity
            item.quantity = entry.quantity
            if quantity != entry.quantity {
                context.insert(StockEntry(itemPosition: entry.pos, who: who, text: "Rückgängig: Abgleich",
                                          delta: entry.quantity - quantity, after: entry.quantity, isUndo: true))
            }
        }
        guard context.saveLogged("sync.undo") else {
            context.rollback()
            return false
        }
        rename(file)
        return true
    }

    private static func before(_ item: Item) -> SyncSnapshot.Before {
        SyncSnapshot.Before(pos: item.position, values: Dictionary(zip(Item.columns, item.exportValues), uniquingKeysWith: { first, _ in first }),
                            extra: item.extraFields, origin: item.originJSON, sourceKey: item.sourceKey, status: item.statusRaw,
                            imageFile: item.imageFile, extraImages: item.extraImages, quantity: item.quantity, minQuantity: item.minQuantity)
    }

    private static func present(_ probe: Item, images: URL, column: String?, row: [String: String]) {
        guard let column, let value = row[column], !value.isEmpty else { return }
        let names = SourceImportStore.fileNames(value)
        let found = names.filter { FileManager.default.fileExists(atPath: images.appendingPathComponent($0).path) }
        probe.imageFile = found.first ?? ""
        probe.extraImages = found.dropFirst().joined(separator: "|")
        var fields = probe.extraFields
        if found.count < names.count { fields[column] = value } else { fields.removeValue(forKey: column) }
        probe.extraFields = fields
    }

    private static func isImage(_ url: URL) -> Bool { SourceEngine.imageKinds.contains(url.pathExtension.lowercased()) }

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    @discardableResult
    private static func write(_ snapshot: SyncSnapshot, to file: URL) -> Bool {
        guard let data = try? encoder().encode(snapshot) else { return false }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func stampName(_ date: Date, in folder: URL) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let stem = formatter.string(from: date)
        var name = stem + ".json"
        var number = 2
        while FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path) {
            name = stem + "-\(number).json"
            number += 1
        }
        return name
    }

    private static func rename(_ file: URL) {
        let named = file.deletingLastPathComponent().appendingPathComponent(file.deletingPathExtension().lastPathComponent + "-zurueck.json")
        try? FileManager.default.moveItem(at: file, to: named)
    }

    private static func prune(_ folder: URL) {
        let all = snapshots(in: folder)
        guard all.count > keep else { return }
        let aside = folder.appendingPathComponent("Aeltere", isDirectory: true)
        try? FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
        for file in all.prefix(all.count - keep) {
            try? FileManager.default.moveItem(at: file, to: aside.appendingPathComponent(file.lastPathComponent))
        }
    }
}
