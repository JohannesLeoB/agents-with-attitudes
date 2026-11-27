import Core
import CryptoKit
import Foundation
import SwiftData

public typealias DatasetRows = [String: [[String: String]]]

@MainActor
public enum DatasetFileEngine {
    public static let schema = Schema([Item.self, Relation.self, StockEntry.self, Attachment.self, BomLine.self,
                                       Basket.self, BasketLine.self, Checkout.self, CheckoutLine.self, Project.self, ProjectLine.self])

    private static let clock = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let halfMillisecond = 0.0005
    private static let rank = "_rank"
    private static let sourceKey = "_source_key"
    private static let origin = "_origin"

    public static func tables(of context: ModelContext) throws -> DatasetRows {
        func all<T: PersistentModel>(_ type: T.Type) throws -> [T] { try context.fetch(FetchDescriptor<T>()) }
        var tables: DatasetRows = [:]
        tables[DatasetTable.items.rawValue] = try all(Item.self).map(row)
        tables[DatasetTable.relations.rawValue] = try all(Relation.self).map {
            ["pos_a": String($0.positionA), "kind": $0.kindRaw, "pos_b": String($0.positionB), "note": $0.note]
        }
        tables[DatasetTable.stock.rawValue] = try all(StockEntry.self).map {
            ["pos": String($0.itemPosition), "date": day($0.date), "who": $0.who, "reason": $0.reasonRaw, "text": $0.text, "delta": String($0.delta),
             "after": String($0.after), "reverted": flag($0.reverted), "undo": flag($0.isUndo)]
        }
        tables[DatasetTable.attachments.rawValue] = try all(Attachment.self).map {
            ["pos": String($0.itemPosition), "file": $0.filename, "title": $0.title, "added": day($0.added)]
        }
        tables[DatasetTable.parts.rawValue] = try all(BomLine.self).map {
            ["parent": String($0.parentPosition), "child": String($0.childPosition), "qty": String($0.qty)]
        }
        tables[DatasetTable.baskets.rawValue] = try all(Basket.self).map {
            ["uid": $0.uid.uuidString, "name": $0.name, "created": day($0.created)]
        }
        tables[DatasetTable.basketLines.rawValue] = try all(BasketLine.self).map {
            ["basket": $0.basketUID.uuidString, "pos": String($0.position), "qty": String($0.qty)]
        }
        tables[DatasetTable.checkouts.rawValue] = try all(Checkout.self).map {
            ["uid": $0.uid.uuidString, "receipt": String($0.receiptNumber), "date": day($0.date), "recipient": $0.recipient, "note": $0.note,
             "basket": $0.basketName, "reverted": flag($0.reverted), "reverted_date": $0.revertedDate.map(day) ?? ""]
        }
        tables[DatasetTable.checkoutLines.rawValue] = try all(CheckoutLine.self).map {
            ["checkout": $0.checkoutUID.uuidString, "pos": String($0.position), "qty": String($0.qty), "name": $0.name]
        }
        tables[DatasetTable.projects.rawValue] = try all(Project.self).map {
            ["uid": $0.uid.uuidString, "name": $0.name, "number": $0.number, "note": $0.note, "status": $0.status.rawValue, "created": day($0.created),
             "reference": $0.reference]
        }
        tables[DatasetTable.projectLines.rawValue] = try all(ProjectLine.self).map {
            ["project": $0.projectUID.uuidString, "pos": String($0.position), "qty": String($0.qty), "assembly": String($0.assemblyPosition),
             "state": $0.state.rawValue, "consumed": $0.consumedDate.map(day) ?? ""]
        }
        for table in DatasetTable.allCases {
            tables[table.rawValue] = sorted(tables[table.rawValue] ?? [], table: table)
        }
        return tables
    }

    public static func row(_ item: Item) -> [String: String] {
        var row = item.extraFields
        for (column, value) in zip(Item.columns, item.exportValues) { row[column] = value }
        row["Status"] = item.status.rawValue
        row["Mindestbestand"] = String(item.minQuantity)
        row["Sollbestand"] = String(item.targetQuantity)
        row["Weitere_Bilder"] = item.extraImages
        row[rank] = String(item.customRank)
        row[sourceKey] = item.sourceKey
        row[origin] = item.originJSON
        return row
    }

    public static func fill(_ item: Item, from row: [String: String]) {
        for (column, path) in SourceSyncStore.texts { item[keyPath: path] = row[column] ?? "" }
        for (column, path) in SourceSyncStore.numbers { item[keyPath: path] = NumberText.parse(row[column] ?? "") }
        let quantity = row["Menge"] ?? ""
        item.quantity = Int(quantity) ?? NumberText.parse(quantity).flatMap(NumberText.count) ?? 0
        item.statusRaw = row["Status"] ?? ItemStatus.active.rawValue
        item.minQuantity = Int(row["Mindestbestand"] ?? "") ?? 0
        item.targetQuantity = Int(row["Sollbestand"] ?? "") ?? 0
        item.extraImages = row["Weitere_Bilder"] ?? ""
        item.customRank = Int(row[rank] ?? "") ?? 0
        item.sourceKey = row[sourceKey] ?? ""
        item.originJSON = row[origin] ?? ""
        item.extraFields = row.filter { !Item.reservedColumns.contains($0.key) && ![rank, sourceKey, origin].contains($0.key) }
    }

    @discardableResult
    public static func apply(_ file: DatasetFile, to context: ModelContext) throws -> Int {
        var changed = file.isLoose ? try applyLoose(file.rows(of: .items), to: context) : try applyItems(file.rows(of: .items), to: context)
        guard !file.isLoose else { return changed }
        let present = try tables(of: context)
        for table in DatasetTable.allCases where table != .items {
            let incoming = keyed(file.rows(of: table), table: table)
            let current = keyed(present[table.rawValue] ?? [], table: table)
            guard incoming != current else { continue }
            changed += Set(incoming.keys).union(current.keys).filter { incoming[$0] != current[$0] }.count
            try replace(table, with: file.rows(of: table), in: context)
        }
        return changed
    }

    public static func shadow(from old: DatasetRows, to new: DatasetRows) -> [DataFlowShadow] {
        var changes: [DataFlowShadow] = []
        for table in DatasetTable.allCases {
            let before = keyed(old[table.rawValue] ?? [], table: table)
            let after = keyed(new[table.rawValue] ?? [], table: table)
            for key in Set(before.keys).union(after.keys).sorted() where before[key] != after[key] {
                changes.append(DataFlowShadow(table: table.rawValue, key: key, before: before[key], after: after[key]))
            }
        }
        return changes
    }

    public static func merge(base: DatasetRows, folder: DatasetRows, app: DatasetRows) -> (tables: DatasetRows, kept: Int) {
        var result = folder
        var kept = 0
        for table in DatasetTable.allCases {
            let old = keyed(base[table.rawValue] ?? [], table: table)
            let theirs = keyed(folder[table.rawValue] ?? [], table: table)
            let ours = keyed(app[table.rawValue] ?? [], table: table)
            var rows: [[String: String]] = []
            for key in Set(old.keys).union(theirs.keys).union(ours.keys) {
                let pick = ours[key] == old[key] ? theirs[key] : ours[key]
                if pick != theirs[key] { kept += 1 }
                if let pick { rows.append(pick) }
            }
            result[table.rawValue] = sorted(rows, table: table)
        }
        return (result, kept)
    }

    public static func undo(_ shadow: [DataFlowShadow], on tables: DatasetRows) -> (tables: DatasetRows, kept: Int) {
        var result = tables
        var kept = 0
        for (name, changes) in Dictionary(grouping: shadow, by: \.table) {
            guard let table = DatasetTable(rawValue: name) else { continue }
            var rows = keyed(result[name] ?? [], table: table)
            for change in changes {
                guard rows[change.key] == change.after else {
                    kept += 1
                    continue
                }
                rows[change.key] = change.before
            }
            result[name] = sorted(Array(rows.values), table: table)
        }
        return (result, kept)
    }

    public static func agrees(_ file: DatasetFile, schema: Schema = schema) -> Bool {
        guard let memory = try? ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]) else {
            return false
        }
        let context = ModelContext(memory)
        guard (try? apply(file, to: context)) != nil, (try? context.save()) != nil else { return false }
        return (try? tables(of: context)) == file.tables
    }

    public static func pictures(in rows: [[String: String]]) -> [String] {
        rows.flatMap { row in
            [row["Bilddatei"] ?? ""] + (row["Weitere_Bilder"] ?? "").split(separator: "|").map(String.init)
        }.filter { !$0.isEmpty }
    }

    public static func keyed(_ rows: [[String: String]], table: DatasetTable) -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        for row in sorted(rows, table: table) {
            let key = table.key(of: row)
            var free = key
            var number = 2
            while result[free] != nil {
                free = key + "#" + String(number)
                number += 1
            }
            result[free] = row
        }
        return result
    }

    private static func sorted(_ rows: [[String: String]], table: DatasetTable) -> [[String: String]] {
        let ordered = rows.map { (table.key(of: $0), text($0), $0) }
        return ordered.sorted { left, right in
            if table == .items, let a = Int(left.0), let b = Int(right.0), a != b { return a < b }
            return left.0 == right.0 ? left.1 < right.1 : left.0 < right.0
        }.map { $0.2 }
    }

    private static func text(_ row: [String: String]) -> String {
        row.keys.sorted().map { $0 + "=" + (row[$0] ?? "") }.joined(separator: "\u{1F}")
    }

    private static func applyItems(_ rows: [[String: String]], to context: ModelContext) throws -> Int {
        let existing = try context.fetch(FetchDescriptor<Item>())
        var byPosition = Dictionary(existing.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<Int>()
        var changed = 0
        for incoming in rows {
            guard let position = Int(incoming["Pos"] ?? ""), seen.insert(position).inserted else { continue }
            if let item = byPosition[position] {
                guard row(item) != incoming else { continue }
                fill(item, from: incoming)
            } else {
                let item = Item(position: position)
                fill(item, from: incoming)
                context.insert(item)
                byPosition[position] = item
            }
            changed += 1
        }
        for item in existing where !seen.contains(item.position) {
            context.delete(item)
            changed += 1
        }
        return changed
    }

    private static func applyLoose(_ rows: [[String: String]], to context: ModelContext) throws -> Int {
        var summary = InventoryStore.ImportSummary()
        guard InventoryStore.importItems(rows, into: context, summary: &summary) else { throw SourceFailure.unapplied }
        return summary.itemsAdded + summary.itemsUpdated
    }

    static let positionColumns: [DatasetTable: [String]] = [.items: ["Pos"], .relations: ["pos_a", "pos_b"], .stock: ["pos"], .attachments: ["pos"],
                                                            .parts: ["parent", "child"], .basketLines: ["pos"], .projectLines: ["pos"]]

    public static func rows(touching position: Int, in tables: DatasetRows) -> DatasetRows {
        let pos = String(position)
        var out: DatasetRows = [:]
        for (table, columns) in positionColumns {
            let found = (tables[table.rawValue] ?? []).filter { row in columns.contains { row[$0] == pos } }
            if !found.isEmpty { out[table.rawValue] = found }
        }
        return out
    }

    public static func rows(_ rows: DatasetRows, moving position: Int, to free: Int) -> DatasetRows {
        let old = String(position), new = String(free)
        var out = rows
        for (table, columns) in positionColumns {
            out[table.rawValue] = rows[table.rawValue]?.map { row in
                columns.reduce(into: row) { row, column in if row[column] == old { row[column] = new } }
            }
        }
        return out
    }

    public static func restore(_ rows: DatasetRows, into context: ModelContext) throws {
        for row in rows[DatasetTable.items.rawValue] ?? [] {
            guard let position = Int(row["Pos"] ?? "") else { continue }
            let item = Item(position: position)
            fill(item, from: row)
            context.insert(item)
        }
        for table in DatasetTable.allCases where table != .items {
            if let found = rows[table.rawValue] { try replace(table, with: found, in: context, clearing: false) }
        }
    }

    private static func replace(_ table: DatasetTable, with rows: [[String: String]], in context: ModelContext, clearing: Bool = true) throws {
        func clear<T: PersistentModel>(_ type: T.Type) throws {
            guard clearing else { return }
            for model in try context.fetch(FetchDescriptor<T>()) { context.delete(model) }
        }
        func int(_ row: [String: String], _ key: String) -> Int { Int(row[key] ?? "") ?? 0 }
        func uid(_ row: [String: String], _ key: String) -> UUID { stableUID(row[key] ?? "") }
        func date(_ row: [String: String], _ key: String) -> Date { (try? clock.parse(row[key] ?? "")) ?? Date() }
        func optionalDate(_ row: [String: String], _ key: String) -> Date? { try? clock.parse(row[key] ?? "") }
        func bool(_ row: [String: String], _ key: String) -> Bool { row[key] == flag(true) }
        switch table {
        case .items: return
        case .relations:
            try clear(Relation.self)
            for row in rows {
                let relation = Relation(positionA: int(row, "pos_a"), kind: .belongsTo, positionB: int(row, "pos_b"), note: row["note"] ?? "")
                relation.kindRaw = row["kind"] ?? ""
                context.insert(relation)
            }
        case .stock:
            try clear(StockEntry.self)
            for row in rows {
                let entry = StockEntry(itemPosition: int(row, "pos"), who: row["who"] ?? "", reason: .correction, text: row["text"] ?? "",
                                       delta: int(row, "delta"), after: int(row, "after"), isUndo: bool(row, "undo"))
                entry.reasonRaw = row["reason"] ?? ""
                entry.date = date(row, "date")
                entry.reverted = bool(row, "reverted")
                context.insert(entry)
            }
        case .attachments:
            try clear(Attachment.self)
            for row in rows {
                let attachment = Attachment(itemPosition: int(row, "pos"), filename: row["file"] ?? "", title: row["title"] ?? "")
                attachment.added = date(row, "added")
                context.insert(attachment)
            }
        case .parts:
            try clear(BomLine.self)
            for row in rows { context.insert(BomLine(parentPosition: int(row, "parent"), childPosition: int(row, "child"), qty: int(row, "qty"))) }
        case .baskets:
            try clear(Basket.self)
            for row in rows {
                let basket = Basket(name: row["name"] ?? "")
                basket.uid = uid(row, "uid")
                basket.created = date(row, "created")
                context.insert(basket)
            }
        case .basketLines:
            try clear(BasketLine.self)
            for row in rows { context.insert(BasketLine(basketUID: uid(row, "basket"), position: int(row, "pos"), qty: int(row, "qty"))) }
        case .checkouts:
            try clear(Checkout.self)
            for row in rows {
                let checkout = Checkout(receiptNumber: int(row, "receipt"), recipient: row["recipient"] ?? "", note: row["note"] ?? "",
                                        basketName: row["basket"] ?? "")
                checkout.uid = uid(row, "uid")
                checkout.date = date(row, "date")
                checkout.reverted = bool(row, "reverted")
                checkout.revertedDate = optionalDate(row, "reverted_date")
                context.insert(checkout)
            }
        case .checkoutLines:
            try clear(CheckoutLine.self)
            for row in rows {
                context.insert(CheckoutLine(checkoutUID: uid(row, "checkout"), position: int(row, "pos"), qty: int(row, "qty"), name: row["name"] ?? ""))
            }
        case .projects:
            try clear(Project.self)
            for row in rows {
                let project = Project(name: row["name"] ?? "", number: row["number"] ?? "", note: row["note"] ?? "")
                project.uid = uid(row, "uid")
                project.statusRaw = row["status"] ?? project.statusRaw
                project.created = date(row, "created")
                project.reference = row["reference"] ?? ""
                context.insert(project)
            }
        case .projectLines:
            try clear(ProjectLine.self)
            for row in rows {
                let line = ProjectLine(projectUID: uid(row, "project"), position: int(row, "pos"), qty: int(row, "qty"),
                                       assemblyPosition: int(row, "assembly"))
                line.stateRaw = row["state"] ?? line.stateRaw
                line.consumedDate = optionalDate(row, "consumed")
                context.insert(line)
            }
        }
    }

    static func stableUID(_ text: String) -> UUID {
        if let uid = UUID(uuidString: text) { return uid }
        guard !text.isEmpty else { return UUID() }
        var bytes = Array(SHA256.hash(data: Data(text.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    static let filledIn: [DatasetTable: (dates: [String], keys: [String])] = [
        .stock: (["date"], []), .attachments: (["added"], []), .baskets: (["created"], ["uid"]), .basketLines: ([], ["basket"]),
        .checkouts: (["date"], ["uid"]), .checkoutLines: ([], ["checkout"]), .projects: (["created"], ["uid"]), .projectLines: ([], ["project"]),
    ]

    public static func fillIns(_ file: DatasetFile) -> Int {
        guard !file.isLoose else { return 0 }
        var count = 0
        for (table, fields) in filledIn {
            for row in file.rows(of: table) {
                count += fields.dates.filter { (try? clock.parse(row[$0] ?? "")) == nil }.count
                count += fields.keys.filter { (row[$0] ?? "").isEmpty }.count
            }
        }
        return count
    }

    private static func day(_ date: Date) -> String { clock.format(date.addingTimeInterval(halfMillisecond)) }

    private static func flag(_ on: Bool) -> String { on ? "true" : "false" }
}
