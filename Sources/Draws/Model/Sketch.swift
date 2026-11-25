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

public enum SketchCertainty: String, Codable, CaseIterable, Sendable {
    case measured
    case adopted
    case estimated

    public var key: String { "draws.sketch.certainty." + rawValue }

    public var next: SketchCertainty {
        switch self {
        case .measured: .adopted
        case .adopted: .estimated
        case .estimated: .measured
        }
    }
}

public struct SketchSnapping: Equatable, Sendable {
    public var endpoints: Bool
    public var angleStep: Double
    public var lengthStep: Double

    public init(endpoints: Bool = true, angleStep: Double = 0, lengthStep: Double = 0) {
        self.endpoints = endpoints
        self.angleStep = angleStep
        self.lengthStep = lengthStep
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
    public var certainty: SketchCertainty

    public init(id: String = UUID().uuidString, kind: SketchKind, layer: String, from: SketchPoint, to: SketchPoint,
                certainty: SketchCertainty = .estimated) {
        self.id = id
        self.kind = kind
        self.layer = layer
        self.from = from
        self.to = to
        self.certainty = certainty
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, layer, from, to, certainty
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = try values.decode(SketchKind.self, forKey: .kind)
        layer = try values.decodeIfPresent(String.self, forKey: .layer) ?? ""
        from = try values.decode(SketchPoint.self, forKey: .from)
        to = try values.decode(SketchPoint.self, forKey: .to)
        certainty = (try? values.decodeIfPresent(SketchCertainty.self, forKey: .certainty)) ?? .estimated
    }

    public var heading: Double {
        let degrees = atan2(to.y - from.y, to.x - from.x) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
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

public struct SketchMark: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public var symbol: String
    public var layer: String
    public var at: SketchPoint
    public var angle: Double
    public var count: Int
    public var height: Double?
    public var label: String

    public init(id: String = UUID().uuidString, symbol: String, layer: String, at: SketchPoint, angle: Double = 0, count: Int = 1,
                height: Double? = nil, label: String = "") {
        self.id = id
        self.symbol = symbol
        self.layer = layer
        self.at = at
        self.angle = angle
        self.count = count
        self.height = height
        self.label = label
    }

    enum CodingKeys: String, CodingKey {
        case id, symbol, layer, at, angle, count, height, label
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        symbol = try values.decodeIfPresent(String.self, forKey: .symbol) ?? ""
        layer = try values.decodeIfPresent(String.self, forKey: .layer) ?? ""
        at = try values.decode(SketchPoint.self, forKey: .at)
        angle = try values.decodeIfPresent(Double.self, forKey: .angle) ?? 0
        count = try values.decodeIfPresent(Int.self, forKey: .count) ?? 1
        height = try values.decodeIfPresent(Double.self, forKey: .height)
        label = try values.decodeIfPresent(String.self, forKey: .label) ?? ""
    }

    public var isPin: Bool { symbol.isEmpty }
}

/// A freehand line drawn with the pen: points in world units, each with the line's width there.
public struct SketchInk: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var layer: String
    public var points: [SketchPoint]
    public var widths: [Double]

    public init(id: String = UUID().uuidString, layer: String, points: [SketchPoint], widths: [Double]) {
        self.id = id
        self.layer = layer
        self.points = points
        self.widths = widths
    }

    public func touches(_ point: SketchPoint, within reach: Double) -> Bool {
        points.contains { $0.distance(to: point) <= reach }
    }
}

public struct Sketch: Codable, Hashable, Sendable {
    public var strokes: [SketchStroke]
    public var marks: [SketchMark]
    public var inks: [SketchInk] = []
    public var underlay: SketchUnderlay?

    public init(strokes: [SketchStroke] = [], marks: [SketchMark] = [], underlay: SketchUnderlay? = nil) {
        self.strokes = strokes
        self.marks = marks
        self.underlay = underlay
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        strokes = try values.decodeIfPresent([SketchStroke].self, forKey: .strokes) ?? []
        marks = try values.decodeIfPresent([SketchMark].self, forKey: .marks) ?? []
        inks = try values.decodeIfPresent([SketchInk].self, forKey: .inks) ?? []
        underlay = try values.decodeIfPresent(SketchUnderlay.self, forKey: .underlay)
    }

    public var isEmpty: Bool { strokes.isEmpty && marks.isEmpty && inks.isEmpty }

    public func mark(near point: SketchPoint, within reach: Double, layers: Set<String>) -> SketchMark? {
        marks.filter { layers.contains($0.layer) }
            .map { (mark: $0, distance: $0.at.distance(to: point)) }
            .filter { $0.distance <= reach }
            .min { $0.distance < $1.distance }?.mark
    }

    public var ends: [SketchPoint] { strokes.flatMap { [$0.from, $0.to] } }

    /// Every drawn point, for fitting the view: line ends and the pen's points.
    public var drawnPoints: [SketchPoint] { ends + inks.flatMap(\.points) }

    public func stroke(near point: SketchPoint, within reach: Double, layers: Set<String>) -> SketchStroke? {
        strokes.filter { layers.contains($0.layer) }
            .map { (stroke: $0, distance: $0.distance(to: point)) }
            .filter { $0.distance <= reach }
            .min { $0.distance < $1.distance }?.stroke
    }
}
