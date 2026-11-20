import Foundation

public enum FrontType: String, Codable, CaseIterable, Sendable {
    case door, drawers, appliance, open, glass

    static let setupDrawer = "drawer"

    init?(setupWord: String) {
        self.init(rawValue: setupWord == Self.setupDrawer ? Self.drawers.rawValue : setupWord)
    }
}

public enum HingeSide: String, Codable, Sendable { case left, right, pair }

public enum Appliance: String, Codable, CaseIterable, Sendable { case oven, dishwasher, fridge, hob, sink }

public struct Front: Hashable, Sendable {
    public var type: FrontType
    public var side: HingeSide?
    public var drawers: [String]?
    public var count: Int?
    public var appliance: Appliance?
    public var height: Double?
    public var material: String?

    public init(type: FrontType, side: HingeSide? = nil, drawers: [String]? = nil, count: Int? = nil,
                appliance: Appliance? = nil, height: Double? = nil, material: String? = nil) {
        self.type = type; self.side = side; self.drawers = drawers; self.count = count
        self.appliance = appliance; self.height = height; self.material = material
    }
}
