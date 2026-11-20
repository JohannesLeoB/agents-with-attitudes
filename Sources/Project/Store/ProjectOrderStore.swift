import Foundation

public struct ProjectOrderStore {
    static let sortKey = "projects.list.sort"
    static let groupKey = "projects.list.group"
    static let customOrderKey = "projects.list.manual"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func order() -> ProjectOrder {
        ProjectOrder(sort: defaults.string(forKey: Self.sortKey).flatMap(ProjectSort.init(rawValue:)) ?? .number,
                     group: defaults.string(forKey: Self.groupKey).flatMap(ProjectGrouping.init(rawValue:)) ?? .none)
    }

    public func save(_ order: ProjectOrder) {
        defaults.set(order.sort.rawValue, forKey: Self.sortKey)
        defaults.set(order.group.rawValue, forKey: Self.groupKey)
    }

    public func customOrder() -> [String] {
        defaults.stringArray(forKey: Self.customOrderKey) ?? []
    }

    public func save(customOrder: [String]) {
        defaults.set(customOrder, forKey: Self.customOrderKey)
    }
}
