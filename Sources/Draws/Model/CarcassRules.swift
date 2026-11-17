import Foundation

public struct CarcassRules: Codable, Equatable, Sendable {
    public var frontThickness: Double
    public var gap: Double
    public var plinthSetback: Double
    public var overhang: Double
    public var wallBottom: Double
    public var drawers: [String: [Double]]
    public var sink: Inlay?

    public init(frontThickness: Double = 0, gap: Double = 0, plinthSetback: Double = 0, overhang: Double = 0, wallBottom: Double = 0,
                drawers: [String: [Double]] = [:], sink: Inlay? = nil) {
        self.frontThickness = frontThickness
        self.gap = gap
        self.plinthSetback = plinthSetback
        self.overhang = overhang
        self.wallBottom = wallBottom
        self.drawers = drawers
        self.sink = sink
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        frontThickness = try values.decodeIfPresent(Double.self, forKey: .frontThickness) ?? 0
        gap = try values.decodeIfPresent(Double.self, forKey: .gap) ?? 0
        plinthSetback = try values.decodeIfPresent(Double.self, forKey: .plinthSetback) ?? 0
        overhang = try values.decodeIfPresent(Double.self, forKey: .overhang) ?? 0
        wallBottom = try values.decodeIfPresent(Double.self, forKey: .wallBottom) ?? 0
        drawers = try values.decodeIfPresent([String: [Double]].self, forKey: .drawers) ?? [:]
        sink = try values.decodeIfPresent(Inlay.self, forKey: .sink)
    }

    public func shares(_ count: Int) -> [Double] {
        let count = max(count, 1)
        let given = (drawers[String(count)] ?? []).filter { $0 > 0 }
        let shares = given.count == count ? given : Array(repeating: 1.0, count: count)
        let sum = shares.reduce(0, +)
        return shares.map { $0 / sum }
    }
}

public struct Inlay: Codable, Equatable, Sendable {
    public var width: Double
    public var depth: Double
    public var fromFront: Double

    public init(width: Double, depth: Double, fromFront: Double) {
        self.width = width
        self.depth = depth
        self.fromFront = fromFront
    }
}
