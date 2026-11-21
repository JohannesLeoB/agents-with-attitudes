import Foundation

public struct SketchPoint: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: SketchPoint) -> Double {
        hypot(other.x - x, other.y - y)
    }
}

public enum SketchKind: String, Codable, Sendable {
    case line
    case measure
}

public struct SketchStroke: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var kind: SketchKind
    public var layer: String
    public var from: SketchPoint
    public var to: SketchPoint

    public init(id: String = UUID().uuidString, kind: SketchKind, layer: String, from: SketchPoint, to: SketchPoint) {
        self.id = id
        self.kind = kind
        self.layer = layer
        self.from = from
        self.to = to
    }

    public var length: Double { from.distance(to: to) }

    public func distance(to point: SketchPoint) -> Double {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let span = dx * dx + dy * dy
        guard span > 0 else { return from.distance(to: point) }
        let along = min(max(((point.x - from.x) * dx + (point.y - from.y) * dy) / span, 0), 1)
        return point.distance(to: SketchPoint(x: from.x + along * dx, y: from.y + along * dy))
    }
}

public struct SketchUnderlay: Codable, Hashable, Sendable {
    public var path: String
    public var scale: Double?
    public var calibrated: Bool

    public init(path: String, scale: Double? = nil, calibrated: Bool = false) {
        self.path = path
        self.scale = scale
        self.calibrated = calibrated
    }
}

public struct Sketch: Codable, Hashable, Sendable {
    public var strokes: [SketchStroke]
    public var underlay: SketchUnderlay?

    public init(strokes: [SketchStroke] = [], underlay: SketchUnderlay? = nil) {
        self.strokes = strokes
        self.underlay = underlay
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        strokes = try values.decodeIfPresent([SketchStroke].self, forKey: .strokes) ?? []
        underlay = try values.decodeIfPresent(SketchUnderlay.self, forKey: .underlay)
    }

    public var isEmpty: Bool { strokes.isEmpty }

    public var ends: [SketchPoint] { strokes.flatMap { [$0.from, $0.to] } }

    public func stroke(near point: SketchPoint, within reach: Double, layers: Set<String>) -> SketchStroke? {
        strokes.filter { layers.contains($0.layer) }
            .map { (stroke: $0, distance: $0.distance(to: point)) }
            .filter { $0.distance <= reach }
            .min { $0.distance < $1.distance }?.stroke
    }
}
