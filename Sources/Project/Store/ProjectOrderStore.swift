import Foundation

public struct ProjectOrderStore {
    static let sortKey = "projects.list.sort"
    static let groupKey = "projects.list.group"
    static let manualKey = "projects.list.manual"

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

    public func manual() -> [String] {
        defaults.stringArray(forKey: Self.manualKey) ?? []
    }

    public func save(manual: [String]) {
        defaults.set(manual, forKey: Self.manualKey)
    }
}
