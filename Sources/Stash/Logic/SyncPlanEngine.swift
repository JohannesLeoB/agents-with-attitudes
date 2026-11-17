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

    static func plan(_ pull: SourcePull, mapping: SourceMapping, items: [Item]) async -> SyncPlan {
        let table = pull.table
        let followed = follow(mapping, table: table)
        let active = OriginEngine.compared(followed.mapping).filter { Set(table.columns).contains($0.name) }
        var plan = SyncPlan(fetched: pull.fetched, complete: pull.complete, rows: table.rows.count, mapping: followed.mapping)
        plan.renamed = followed.renamed
        plan.newColumns = followed.newColumns
        plan.missingColumns = followed.missing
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
            let now = OriginEngine.probe(row, mapping: followed.mapping, position: item.position)
            let origin = OriginEngine.decode(item.originJSON)
            let last = origin.map { OriginEngine.probe(renamedValues($0.values, followed.renamed), mapping: followed.mapping, position: item.position) }
            let kept = origin?.keptColumns ?? []
            var changed = false
            for column in active {
                let local = OriginEngine.text(column.role, column: column.name, of: item, mapping: followed.mapping)
                let incoming = OriginEngine.text(column.role, column: column.name, of: now, mapping: followed.mapping)
                guard local != incoming else { continue }
                var conflict = false
                if let last {
                    let before = OriginEngine.text(column.role, column: column.name, of: last, mapping: followed.mapping)
                    if before == incoming, kept.contains(column.name) { continue }
                    conflict = local != before
                }
                plan.changes.append(SyncPlan.FieldChange(key: key, position: item.position, name: item.name, column: column.name,
                                                         local: local, incoming: row[column.name] ?? "", conflict: conflict))
                referenced += SourceImportStore.fileNames(row[column.name] ?? "")
                changed = true
            }
            if changed { plan.incoming[key] = row } else { plan.unchanged += 1 }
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
}
