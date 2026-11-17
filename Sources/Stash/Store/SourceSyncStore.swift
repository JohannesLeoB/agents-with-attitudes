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
                      folder: URL, files: [String: URL], fresh: Set<String> = [], context: ModelContext, at: Date = Date()) -> SyncReceipt? {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        func held(_ position: Int, _ key: String) -> Item? {
            guard let item = byPosition[position], !key.isEmpty, item.sourceKey == key else { return nil }
            return item
        }
        let grouped = Dictionary(grouping: plan.changes.filter { held($0.position, $0.key) != nil }, by: \.position)
        let gone = choices.archiveGone ? plan.gone.compactMap { held($0.position, $0.key) }.filter { $0.status != .archived } : []
        let back = plan.back.compactMap { held($0.position, $0.key) }
        if !plan.renamed.isEmpty {
            for item in items {
                guard let origin = OriginEngine.decode(item.originJSON), origin.src == link.source else { continue }
                item.originJSON = OriginEngine.encode(OriginEngine.renamed(origin, plan.renamed))
            }
        }
        let touched = Set(grouped.keys).union(gone.map(\.position)).union(back.map(\.position)).sorted().compactMap { byPosition[$0] }
        var snapshot = SyncSnapshot(at: at, link: SyncSnapshot.Place(space: link.space, table: link.table), created: [],
                                    before: touched.map(state), summary: plan.summary)
        let name = stampName(at, in: folder)
        let file = folder.appendingPathComponent(name)
        guard write(snapshot, to: file) else {
            context.rollback()
            return nil
        }
        let rows = attachmentRows(context)
        let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: attachments.path)) ?? [])
        let documents = Dictionary(files.values.filter { !isImage($0) }.map { ($0.lastPathComponent.lowercased(), $0) },
                                   uniquingKeysWith: { first, _ in first })
        let stamp = OriginStamp(src: link.source, at: at)
        let columns = Dictionary(plan.mapping.columns.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var adopted: [SyncPlan.FieldChange] = []
        for (position, changes) in grouped.sorted(by: { $0.key < $1.key }) {
            guard let item = byPosition[position], let key = changes.first?.key, let row = plan.incoming[key] else { continue }
            let probe = OriginEngine.probe(row, mapping: plan.mapping, position: position)
            present(probe, images: images, column: plan.mapping.column(for: .image), row: row)
            let previous = OriginEngine.decode(item.originJSON)
            var kept = previous?.keptColumns ?? []
            let before = item.quantity
            for change in changes {
                guard let column = columns[change.column] else { continue }
                if choices.keepLocal.contains(change.id) {
                    kept.insert(change.column)
                    continue
                }
                kept.remove(change.column)
                OriginEngine.adopt(column.role, column: column.name, from: probe, into: item, mapping: plan.mapping)
                adopted.append(change)
            }
            if item.quantity != before {
                context.insert(StockEntry(itemPosition: position, who: who, text: "Menge durch Abgleich geändert",
                                          delta: item.quantity - before, after: item.quantity))
            }
            SourceImportStore.attach(row: row, to: position, documents: documents, folder: attachments, context: context)
            var origin = OriginEngine.stamp(stamp, key: key, row: row, mapping: plan.mapping, previous: previous, kept: kept)
            origin.gone = previous?.gone
            item.originJSON = OriginEngine.encode(origin)
        }
        for item in gone {
            item.status = .archived
            mark(item, gone: OriginEngine.iso(at))
        }
        for item in back {
            if choices.revive, item.status == .archived { item.status = .active }
            mark(item, gone: nil)
        }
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
        }
        let conflicted = adopted.filter(\.conflict)
        snapshot.summary = SyncSummary(added: snapshot.created.count,
                                       changed: Set(adopted.map(\.position)).subtracting(conflicted.map(\.position)).count,
                                       conflicts: conflicted.count, gone: gone.count, columns: plan.summary.columns,
                                       back: choices.revive ? back.count : 0, unloaded: plan.unloaded)
        let wrote = Set(touched.map(\.position)).union(snapshot.created)
        snapshot.after = ((try? context.fetch(FetchDescriptor<Item>())) ?? []).filter { wrote.contains($0.position) }
            .sorted { $0.position < $1.position }.map(state)
        let known = Set(rows.map { Mark(pos: $0.itemPosition, file: $0.filename) })
        snapshot.attached = attachmentRows(context).filter { !known.contains(Mark(pos: $0.itemPosition, file: $0.filename)) }
            .map { SyncSnapshot.Attached(pos: $0.itemPosition, file: $0.filename, fresh: fresh.contains($0.filename) || !existing.contains($0.filename)) }
        write(snapshot, to: file)
        guard context.saveLogged("sync.apply") else {
            context.rollback()
            rename(file)
            return nil
        }
        prune(folder)
        return SyncReceipt(file: file, summary: snapshot.summary, at: at)
    }

    static func undo(_ file: URL, attachments: URL? = nil, context: ModelContext) -> SyncUndo? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: file), let snapshot = try? decoder.decode(SyncSnapshot.self, from: data) else { return nil }
        guard snapshot.after != nil else { return SyncUndo(kept: [], outdated: true) }
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        let after = Dictionary((snapshot.after ?? []).map { ($0.pos, $0) }, uniquingKeysWith: { first, _ in first })
        let attached = snapshot.attached ?? []
        let created = Set(snapshot.created)
        let rows = attachmentRows(context)
        var dropped: [Attachment] = []
        var kept = Set<Int>()
        for position in snapshot.created.sorted() {
            guard let item = byPosition[position] else { continue }
            let made = Set(attached.filter { $0.pos == position }.map(\.file))
            let own = rows.filter { $0.itemPosition == position }
            guard let wrote = after[position], fields(state(item)) == fields(wrote), own.allSatisfy({ made.contains($0.filename) }),
                  !linked(position, context: context) else {
                kept.insert(position)
                continue
            }
            dropped += own
            context.delete(item)
        }
        for entry in snapshot.before where !created.contains(entry.pos) {
            guard let item = byPosition[entry.pos] else { continue }
            guard let wrote = after[entry.pos], item.sourceKey == wrote.sourceKey else {
                kept.insert(entry.pos)
                continue
            }
            let now = fields(state(item))
            let was = fields(entry)
            let then = fields(wrote)
            let quantity = item.quantity
            let differing = Set(was.keys).union(then.keys).filter { was[$0] != then[$0] }
            let clashing = differing.filter { now[$0] != then[$0] }
            if !clashing.isEmpty { kept.insert(entry.pos) }
            for key in differing.subtracting(clashing).sorted() where clashing.isEmpty || key != "s:origin" {
                restore(key, was[key], on: item)
            }
            if quantity != item.quantity {
                context.insert(StockEntry(itemPosition: entry.pos, who: who, text: "Rückgängig: Abgleich",
                                          delta: item.quantity - quantity, after: item.quantity, isUndo: true))
            }
            let made = Set(attached.filter { $0.pos == entry.pos }.map(\.file))
            dropped += rows.filter { $0.itemPosition == entry.pos && made.contains($0.filename) }
        }
        let removed = Set(dropped.map(\.persistentModelID))
        for row in dropped { context.delete(row) }
        guard context.saveLogged("sync.undo") else {
            context.rollback()
            return nil
        }
        if let attachments {
            let used = Set(rows.filter { !removed.contains($0.persistentModelID) }.map(\.filename))
            let freed = Set(dropped.map(\.filename))
            for record in attached where record.fresh && freed.contains(record.file) && !used.contains(record.file) {
                try? FileManager.default.removeItem(at: attachments.appendingPathComponent(record.file))
            }
        }
        rename(file)
        return SyncUndo(kept: kept.sorted())
    }

    private struct Mark: Hashable {
        let pos: Int
        let file: String
    }

    private static func attachmentRows(_ context: ModelContext) -> [Attachment] {
        (try? context.fetch(FetchDescriptor<Attachment>())) ?? []
    }

    private static func linked(_ position: Int, context: ModelContext) -> Bool {
        let relations = (try? context.fetchCount(FetchDescriptor<Relation>(predicate: #Predicate { $0.positionA == position || $0.positionB == position }))) ?? 0
        let parts = (try? context.fetchCount(FetchDescriptor<BomLine>(predicate: #Predicate { $0.parentPosition == position || $0.childPosition == position }))) ?? 0
        let baskets = (try? context.fetchCount(FetchDescriptor<BasketLine>(predicate: #Predicate { $0.position == position }))) ?? 0
        let stock = (try? context.fetchCount(FetchDescriptor<StockEntry>(predicate: #Predicate { $0.itemPosition == position }))) ?? 0
        let projects = (try? context.fetchCount(FetchDescriptor<ProjectLine>(predicate: #Predicate { $0.position == position || $0.assemblyPosition == position }))) ?? 0
        let checkouts = (try? context.fetchCount(FetchDescriptor<CheckoutLine>(predicate: #Predicate { $0.position == position }))) ?? 0
        return relations + parts + baskets + stock + projects + checkouts > 0
    }

    private static func mark(_ item: Item, gone: String?) {
        guard var origin = OriginEngine.decode(item.originJSON), origin.gone != gone else { return }
        origin.gone = gone
        item.originJSON = OriginEngine.encode(origin)
    }

    private static func state(_ item: Item) -> SyncSnapshot.Before {
        SyncSnapshot.Before(pos: item.position, values: Dictionary(zip(Item.columns, item.exportValues), uniquingKeysWith: { first, _ in first }),
                            extra: item.extraFields, origin: item.originJSON, sourceKey: item.sourceKey, status: item.statusRaw,
                            imageFile: item.imageFile, extraImages: item.extraImages, quantity: item.quantity, minQuantity: item.minQuantity,
                            targetQuantity: item.targetQuantity, customRank: item.customRank)
    }

    private static func fields(_ state: SyncSnapshot.Before) -> [String: String] {
        var result: [String: String] = [:]
        for (column, value) in state.values where column != "Pos" { result["v:" + column] = value }
        for (key, value) in state.extra { result["x:" + key] = value }
        result["s:origin"] = state.origin
        result["s:sourceKey"] = state.sourceKey
        result["s:status"] = state.status
        result["s:extraImages"] = state.extraImages
        result["s:minQuantity"] = String(state.minQuantity)
        result["s:targetQuantity"] = state.targetQuantity.map(String.init)
        result["s:customRank"] = state.customRank.map(String.init)
        return result
    }

    private static let texts: [String: ReferenceWritableKeyPath<Item, String>] = [
        "Container": \.container, "Hauptkategorie": \.mainCategory, "Unterkategorie": \.subcategory, "Artikelbezeichnung": \.name,
        "Menge_gesichert": \.quantityConfirmed, "Bauform_Masse": \.dimensionsNote, "Elektrische_Parameter": \.electricalParameters,
        "Hersteller": \.manufacturer, "Typ_Modell": \.modelType, "Hersteller_Artikelnr": \.manufacturerNumber, "EAN_Barcode": \.ean,
        "Einheit": \.unit, "Tags": \.tags, "Produktlink": \.productLink, "Datenblatt_Link": \.datasheetLink, "Zustand": \.condition,
        "Konfidenz": \.confidence, "Quelle_Foto": \.photoSource, "SF_Symbol": \.sfSymbol, "Referenzlink": \.referenceLink,
        "Bilddatei": \.imageFile
    ]

    private static let numbers: [String: ReferenceWritableKeyPath<Item, Double?>] = [
        "Breite_mm": \.widthMM, "Hoehe_mm": \.heightMM, "Tiefe_mm": \.depthMM, "Laenge_mm": \.lengthMM,
        "Spannung_V": \.voltageV, "Strom_A": \.currentA, "Rastermass_mm": \.pitchMM
    ]

    private static func restore(_ key: String, _ value: String?, on item: Item) {
        let name = String(key.dropFirst(2))
        switch key.prefix(2) {
        case "x:":
            var extra = item.extraFields
            extra[name] = value
            item.extraFields = extra
        case "v:":
            if let path = texts[name] {
                item[keyPath: path] = value ?? ""
            } else if let path = numbers[name] {
                item[keyPath: path] = NumberText.parse(value ?? "")
            } else if name == "Menge", let quantity = Int(value ?? "") {
                item.quantity = quantity
            }
        default:
            switch name {
            case "origin": item.originJSON = value ?? ""
            case "sourceKey": item.sourceKey = value ?? ""
            case "status": item.statusRaw = value ?? item.statusRaw
            case "extraImages": item.extraImages = value ?? ""
            case "minQuantity": item.minQuantity = Int(value ?? "") ?? item.minQuantity
            case "targetQuantity": item.targetQuantity = Int(value ?? "") ?? item.targetQuantity
            case "customRank": item.customRank = Int(value ?? "") ?? item.customRank
            default: break
            }
        }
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
