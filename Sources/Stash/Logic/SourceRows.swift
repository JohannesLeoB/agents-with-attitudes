import Foundation

public protocol StashSource: Sendable {
    var title: String { get }
    func rows() async throws -> [[String: String]]
}

struct SourceChange: Equatable {
    let position: Int
    let name: String
    let columns: [String]
    let quantityFrom: Int?
    let quantityTo: Int?
}

struct SourceDiff: Equatable {
    var added: [Int] = []
    var changed: [SourceChange] = []
    var unchanged = 0
    var skipped = 0

    var isEmpty: Bool { added.isEmpty && changed.isEmpty }

    var quantityChanges: [SourceChange] { changed.filter { $0.quantityFrom != $0.quantityTo } }

    var text: String {
        var parts: [String] = []
        if !added.isEmpty { parts.append("Neu: \(added.count)") }
        if !changed.isEmpty { parts.append("Geändert: \(changed.count)") }
        if !quantityChanges.isEmpty { parts.append("davon mit neuer Menge: \(quantityChanges.count)") }
        if unchanged > 0 { parts.append("Unverändert: \(unchanged)") }
        if skipped > 0 { parts.append("Übersprungen (ohne Pos): \(skipped)") }
        return parts.isEmpty ? "Die Quelle enthält keine Zeilen." : parts.joined(separator: "\n")
    }
}

public enum SourceRows {
    public static let originColumn = "Quelle"
    public static let originIDColumn = "Quelle_ID"
    public static let columns: [String] = Item.columns + Item.stockColumns

    public static func row(from fields: [String: String], mapping: [String: String], origin: String, originID: String) -> [String: String] {
        var row: [String: String] = [:]
        for column in columns {
            let sourceName = (mapping[column] ?? "").trimmingCharacters(in: .whitespaces)
            let key = sourceName.isEmpty ? column : sourceName
            if let value = fields[key] { row[column] = value }
        }
        if !origin.isEmpty { row[originColumn] = origin }
        if !originID.isEmpty { row[originIDColumn] = originID }
        return row
    }

    static func diff(_ rows: [[String: String]], items: [Item]) -> SourceDiff {
        var result = SourceDiff()
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<Int>()
        for row in rows {
            guard let position = Int((row["Pos"] ?? "").trimmingCharacters(in: .whitespaces)), seen.insert(position).inserted else {
                result.skipped += 1
                continue
            }
            guard let existing = byPosition[position] else { result.added.append(position); continue }
            let probe = Item(position: position)
            for (column, value) in zip(Item.columns, existing.exportValues) { probe.applyExisting(column, value) }
            probe.extraFields = existing.extraFields
            probe.minQuantity = existing.minQuantity
            probe.targetQuantity = existing.targetQuantity
            probe.statusRaw = existing.statusRaw
            probe.update(from: row)
            var columns: [String] = []
            for (index, column) in Item.columns.enumerated() where probe.exportValues[index] != existing.exportValues[index] {
                columns.append(column)
            }
            if probe.minQuantity != existing.minQuantity { columns.append("Mindestbestand") }
            if probe.targetQuantity != existing.targetQuantity { columns.append("Sollbestand") }
            if probe.statusRaw != existing.statusRaw { columns.append("Status") }
            for key in Set(probe.extraFields.keys).union(existing.extraFields.keys).sorted()
            where probe.extraFields[key] != existing.extraFields[key] { columns.append(key) }
            if columns.isEmpty {
                result.unchanged += 1
            } else {
                result.changed.append(SourceChange(position: position, name: existing.name, columns: columns,
                                                   quantityFrom: existing.quantity, quantityTo: probe.quantity))
            }
        }
        result.added.sort()
        result.changed.sort { $0.position < $1.position }
        return result
    }
}

extension Item {
    func applyExisting(_ column: String, _ value: String) {
        update(from: [column: value])
    }
}
