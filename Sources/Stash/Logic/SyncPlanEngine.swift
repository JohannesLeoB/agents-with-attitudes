import Foundation

@MainActor
enum SyncPlanEngine {
    static let step = 500

    struct Followed: Equatable {
        var mapping: SourceMapping
        var renamed: [SyncPlan.ColumnRename] = []
        var newColumns: [String] = []
        var missing: [String] = []
    }

    static func follow(_ mapping: SourceMapping, table: SourceTable) -> Followed {
        let names = Dictionary(table.columnKeys.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
        let present = Set(table.columns)
        var followed = Followed(mapping: mapping)
        var columns: [SourceColumn] = []
        for var column in mapping.columns {
            if let key = column.key, let now = names[key] {
                if now != column.name {
                    followed.renamed.append(SyncPlan.ColumnRename(from: column.name, to: now))
                    column.name = now
                }
            } else if present.contains(column.name) {
                if column.key == nil { column.key = table.columnKeys[column.name] }
            } else if column.role != .skip {
                followed.missing.append(column.name)
            }
            columns.append(column)
        }
        let known = Set(columns.map(\.name))
        for name in table.columns where !known.contains(name) {
            followed.newColumns.append(name)
            let samples = Array(table.rows.compactMap { $0[name] }.filter { !$0.isEmpty }.prefix(3))
            columns.append(SourceColumn(name: name, role: .skip, certainty: .guess, samples: samples, key: table.columnKeys[name]))
        }
        followed.mapping.columns = columns
        return followed
    }

    static func renamedValues(_ values: [String: String], _ renamed: [SyncPlan.ColumnRename]) -> [String: String] {
        guard !renamed.isEmpty else { return values }
        var result = values
        for rename in renamed {
            guard let value = values[rename.from] else { continue }
            result.removeValue(forKey: rename.from)
            result[rename.to] = value
        }
        return result
    }

    static func renamedColumns(_ names: Set<String>, _ renamed: [SyncPlan.ColumnRename]) -> Set<String> {
        guard !renamed.isEmpty else { return names }
        let moves = Dictionary(renamed.map { ($0.from, $0.to) }, uniquingKeysWith: { first, _ in first })
        return Set(names.map { moves[$0] ?? $0 })
    }

    static func plan(_ pull: SourcePull, mapping: SourceMapping, items: [Item]) async -> SyncPlan {
        let table = pull.table
        let followed = follow(mapping, table: table)
        var plan = SyncPlan(fetched: pull.fetched, complete: pull.complete, rows: table.rows.count, mapping: followed.mapping)
        plan.renamed = followed.renamed
        plan.newColumns = followed.newColumns
        plan.missingColumns = followed.missing
        plan.columns = Set(table.columns)
        let active = compared(plan)
        let byKey = Dictionary(items.filter { !$0.sourceKey.isEmpty }.map { ($0.sourceKey, $0) }, uniquingKeysWith: { first, _ in first })
        let titleColumn = followed.mapping.column(for: .title)
        var seen = Set<String>()
        var referenced: [String] = []
        for (index, row) in table.rows.enumerated() {
            if index > 0, index % step == 0 { await Task.yield() }
            let key = table.key(at: index)
            guard !key.isEmpty, seen.insert(key).inserted else {
                plan.skipped += 1
                continue
            }
            guard let item = byKey[key] else {
                plan.added.append(SyncPlan.AddedRow(key: key, title: titleColumn.flatMap { row[$0] } ?? key, row: row))
                referenced += row.values.flatMap(SourceImportStore.fileNames)
                continue
            }
            if isBack(item) { plan.back.append(SyncPlan.GoneRow(position: item.position, name: item.name, key: key)) }
            let changes = compare(key: key, row: row, item: item, plan: plan, active: active)
            plan.changes += changes
            for change in changes { referenced += SourceImportStore.fileNames(row[change.column] ?? "") }
            if changes.isEmpty { plan.unchanged += 1 } else { plan.incoming[key] = row }
        }
        if pull.complete {
            plan.gone = items.filter { !$0.sourceKey.isEmpty && !seen.contains($0.sourceKey) && $0.status != .archived }
                .sorted { $0.position < $1.position }
                .map { SyncPlan.GoneRow(position: $0.position, name: $0.name, key: $0.sourceKey) }
        }
        var files: [SourceFile] = []
        var named = Set<String>()
        for name in referenced where named.insert(name).inserted {
            if let file = pull.files[name] { files.append(file) }
        }
        plan.files = files
        return plan
    }

    static func recheck(_ plan: SyncPlan, items: [Item]) -> SyncPlan {
        var fresh = plan
        fresh.changes = []
        fresh.added = []
        fresh.back = []
        fresh.incoming = [:]
        let active = compared(plan)
        let byKey = Dictionary(items.filter { !$0.sourceKey.isEmpty }.map { ($0.sourceKey, $0) }, uniquingKeysWith: { first, _ in first })
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var order: [String] = []
        var seen = Set<String>()
        for change in plan.changes where seen.insert(change.key).inserted { order.append(change.key) }
        let rows = plan.incoming.merging(plan.added.map { ($0.key, $0.row) }, uniquingKeysWith: { first, _ in first })
        for key in order + plan.added.map(\.key) {
            guard let row = rows[key] else { continue }
            guard let item = byKey[key] else {
                if let added = plan.added.first(where: { $0.key == key }) { fresh.added.append(added) }
                continue
            }
            let changes = compare(key: key, row: row, item: item, plan: plan, active: active)
            fresh.changes += changes
            if !changes.isEmpty { fresh.incoming[key] = row }
        }
        fresh.back = plan.back.filter { row in byPosition[row.position].map { $0.sourceKey == row.key && isBack($0) } ?? false }
        fresh.gone = plan.gone.filter { row in byPosition[row.position].map { $0.sourceKey == row.key && $0.status != .archived } ?? false }
        return fresh
    }

    private static func compared(_ plan: SyncPlan) -> [SourceColumn] {
        OriginEngine.compared(plan.mapping).filter { plan.columns.contains($0.name) }
    }

    private static func isBack(_ item: Item) -> Bool {
        item.status == .archived && OriginEngine.decode(item.originJSON)?.gone != nil
    }

    private static func compare(key: String, row: [String: String], item: Item, plan: SyncPlan, active: [SourceColumn]) -> [SyncPlan.FieldChange] {
        let mapping = plan.mapping
        let now = OriginEngine.probe(row, mapping: mapping, position: item.position)
        let origin = OriginEngine.decode(item.originJSON)
        let last = origin.map { OriginEngine.probe(renamedValues($0.values, plan.renamed), mapping: mapping, position: item.position) }
        let kept = renamedColumns(origin?.keptColumns ?? [], plan.renamed)
        var changes: [SyncPlan.FieldChange] = []
        for column in active {
            let local = OriginEngine.text(column.role, column: column.name, of: item, mapping: mapping)
            let incoming = OriginEngine.text(column.role, column: column.name, of: now, mapping: mapping)
            guard local != incoming else { continue }
            var conflict = false
            if let last {
                let before = OriginEngine.text(column.role, column: column.name, of: last, mapping: mapping)
                if before == incoming, kept.contains(column.name) { continue }
                conflict = local != before
            }
            changes.append(SyncPlan.FieldChange(key: key, position: item.position, name: item.name, column: column.name,
                                                local: local, incoming: row[column.name] ?? "", conflict: conflict))
        }
        return changes
    }
}
