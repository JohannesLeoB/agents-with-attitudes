import Foundation

public enum GroupEngine {
    public static let customField = "Gruppe"
    public static let none = "Ohne Angabe"

    public static func key(_ item: Item, by option: GroupBy) -> String {
        let raw: String
        switch option {
        case .category: raw = item.mainCategory
        case .subcategory: raw = [item.mainCategory, item.subcategory].filter { !$0.isEmpty }.joined(separator: " › ")
        case .container: raw = item.container
        case .manufacturer: raw = item.manufacturer
        case .status: raw = item.status.title
        case .custom: raw = item.extraFields[customField] ?? ""
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? none : trimmed
    }

    public static func groups(_ items: [Item], by option: GroupBy) -> [ItemGroup] {
        var buckets: [String: [Int]] = [:]
        for item in items.sorted(by: { $0.position < $1.position }) { buckets[key(item, by: option), default: []].append(item.position) }
        let titles = buckets.keys.sorted { lhs, rhs in
            if lhs == none { return false }
            if rhs == none { return true }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        return titles.map { ItemGroup(title: $0, positions: buckets[$0] ?? []) }
    }
}
