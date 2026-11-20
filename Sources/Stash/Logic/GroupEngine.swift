import Foundation

public enum GroupEngine {
    public static let customField = "Gruppe"

    public static func group(_ item: Item, by option: GroupBy) -> (title: String, keyed: Bool) {
        let raw: String
        switch option {
        case .category: raw = item.mainCategory
        case .subcategory: raw = [item.mainCategory, item.subcategory].filter { !$0.isEmpty }.joined(separator: " \u{203A} ")
        case .container: raw = item.container
        case .manufacturer: raw = item.manufacturer
        case .status: return (item.status.key, true)
        case .custom: raw = item.extraFields[customField] ?? ""
        }
        return (raw.trimmingCharacters(in: .whitespacesAndNewlines), false)
    }

    public static func groups(_ items: [Item], by option: GroupBy) -> [ItemGroup] {
        var buckets: [String: [Int]] = [:]
        var keyed = false
        for item in items.sorted(by: { $0.position < $1.position }) {
            let found = group(item, by: option)
            keyed = keyed || found.keyed
            buckets[found.title, default: []].append(item.position)
        }
        let titles = buckets.keys.sorted { lhs, rhs in
            if lhs.isEmpty { return false }
            if rhs.isEmpty { return true }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        return titles.map { ItemGroup(title: $0, keyed: keyed && !$0.isEmpty, positions: buckets[$0] ?? []) }
    }
}
