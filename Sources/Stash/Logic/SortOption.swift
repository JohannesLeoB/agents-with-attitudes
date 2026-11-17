import Foundation

public enum SortOption: String, CaseIterable, Identifiable {
    case position, name, container, quantity, maker, custom
    public var id: String { rawValue }

    public var key: String { "stash.sort.option." + rawValue }

    public func areInIncreasingOrder(_ a: Item, _ b: Item) -> Bool {
        switch self {
        case .position: return a.position < b.position
        case .name: return a.name.localizedStandardCompare(b.name) == .orderedAscending
        case .container:
            let order = a.container.localizedStandardCompare(b.container)
            return order == .orderedSame ? a.position < b.position : order == .orderedAscending
        case .quantity: return a.quantity == b.quantity ? a.position < b.position : a.quantity > b.quantity
        case .maker:
            if a.manufacturer.isEmpty != b.manufacturer.isEmpty { return b.manufacturer.isEmpty }
            let order = a.manufacturer.localizedStandardCompare(b.manufacturer)
            return order == .orderedSame ? a.position < b.position : order == .orderedAscending
        case .custom:
            let left = Self.rank(a), right = Self.rank(b)
            return left == right ? a.position < b.position : left < right
        }
    }

    private static func rank(_ item: Item) -> Int { item.customRank > 0 ? item.customRank : Int.max }
}
