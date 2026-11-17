import Foundation

public struct PlanInventory: Equatable, Sendable {
    public var carcasses = 0
    public var sinks = 0
    public var dishwashers = 0
    public var appliances = 0
    public var drawers = 0
    public var open = 0
    public var shelves = 0

    public init() {}

    public var devices: [(key: String, count: Int)] {
        [("sink", sinks), ("dishwasher", dishwashers), ("appliance", appliances)].filter { $0.count > 0 }
    }

    public var accessories: [(key: String, count: Int)] {
        [("drawer", drawers), ("open", open), ("shelves", shelves)].filter { $0.count > 0 }
    }
}
