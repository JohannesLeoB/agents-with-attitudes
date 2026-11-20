import Foundation

public struct KitchenPoint: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct KitchenRun: Hashable, Sendable {
    public var origin: KitchenPoint?
    public var turn: Int?
    public var items: [Cabinet]

    public init(origin: KitchenPoint? = nil, turn: Int? = nil, items: [Cabinet]) {
        self.origin = origin; self.turn = turn; self.items = items
    }
}

public struct KitchenSpec: Hashable, Sendable {
    public var runs: [KitchenRun]
    public var island: KitchenRun?
    public var worktop: Bool
    public var plinth: Bool
    public var wall: Bool
    public var prefix: String?
    public var features: Features?
    public var materials: Materials?

    public init(runs: [KitchenRun], island: KitchenRun? = nil, worktop: Bool = true, plinth: Bool = true, wall: Bool = true,
                prefix: String? = nil, features: Features? = nil, materials: Materials? = nil) {
        self.runs = runs; self.island = island; self.worktop = worktop; self.plinth = plinth; self.wall = wall
        self.prefix = prefix; self.features = features; self.materials = materials
    }

    public var all: [KitchenRun] { runs + (island.map { [$0] } ?? []) }
}
