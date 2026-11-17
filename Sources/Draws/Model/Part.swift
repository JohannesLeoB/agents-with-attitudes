import CoreGraphics
import Foundation

public enum DrawingError: Error, Equatable, Sendable {
    case empty
    case duplicateID(String)
    case invalidPart(String)
    case tooLarge(String)
    case unsupportedView(String)
    case invalidCamera
    case overflow
    case pack([String])
    case sharedPart(String)
    case invalidUnit(String)
}

public struct Part: Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var material: String
    public var x: Double, y: Double, z: Double
    public var w: Double, d: Double, h: Double
    public var role: String?
    public var group: String?
    public var given: [String]?
    public var turn: Turn?
    public var shape: Shape?

    public init(id: String, name: String, material: String,
                x: Double, y: Double, z: Double, w: Double, d: Double, h: Double,
                role: String? = nil, group: String? = nil, given: [String]? = nil, turn: Turn? = nil,
                shape: Shape? = nil) {
        self.id = id; self.name = name; self.material = material
        self.x = x; self.y = y; self.z = z; self.w = w; self.d = d; self.h = h
        self.role = role; self.group = group; self.given = given; self.turn = turn; self.shape = shape
    }

    public func isGiven(_ field: String) -> Bool { given?.contains(field) ?? false }

    var maxX: Double { x + w }
    var maxY: Double { y + d }
    var maxZ: Double { z + h }

    var corners: [Vec] {
        let box = shape?.grid(self) ?? [x, maxX].flatMap { px in [y, maxY].flatMap { py in [z, maxZ].map { pz in (px, py, pz) } } }
        return turn.map { t in box.map(t.spin) } ?? box
    }

    func low(_ axis: Int) -> Double {
        guard turn != nil else { return axis == 0 ? x : (axis == 1 ? y : z) }
        return corners.map { axisValue($0, axis) }.min() ?? 0
    }

    func high(_ axis: Int) -> Double {
        guard turn != nil else { return axis == 0 ? maxX : (axis == 1 ? maxY : maxZ) }
        return corners.map { axisValue($0, axis) }.max() ?? 0
    }

    func center(_ axis: Int) -> Double { (low(axis) + high(axis)) / 2 }
}

extension Part: CustomReflectable {
    public var customMirror: Mirror {
        var children: [Mirror.Child] = [
            ("id", id), ("name", name), ("material", material), ("x", x), ("y", y), ("z", z), ("w", w), ("d", d), ("h", h),
            ("role", role as Any), ("group", group as Any), ("given", given as Any)
        ]
        if let turn { children.append(("turn", turn)) }
        if let shape { children.append(("shape", shape)) }
        return Mirror(self, children: children, displayStyle: .struct)
    }
}

public struct MaterialVariant: Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var slots: [String: String]
    public init(id: String, name: String, slots: [String: String]) { self.id = id; self.name = name; self.slots = slots }
}

public struct DrawingObject: Codable, Sendable {
    public var parts: [Part]
    public var project: [String: String]?
    public var variants: [MaterialVariant]?
    public var blocks: [Panel]?
    public var units: [Unit]?
    public init(parts: [Part], project: [String: String]? = nil, variants: [MaterialVariant]? = nil, blocks: [Panel]? = nil,
                units: [Unit]? = nil) {
        self.parts = parts; self.project = project; self.variants = variants; self.blocks = blocks; self.units = units
    }

    public static func load(_ url: URL) throws -> DrawingObject {
        try JSONDecoder().decode(DrawingObject.self, from: Data(contentsOf: url))
    }
}

public enum Validate {
    public static let limit = 100_000.0

    public static func parts(_ ps: [Part]) throws {
        guard !ps.isEmpty else { throw DrawingError.empty }
        var seen = Set<String>()
        for p in ps {
            if !seen.insert(p.id).inserted { throw DrawingError.duplicateID(p.id) }
            let values = [p.x, p.y, p.z, p.w, p.d, p.h] + (p.turn.map { [$0.pivot.x, $0.pivot.y, $0.pivot.z, $0.deg] } ?? [])
                + (p.shape?.numbers ?? [])
            guard values.allSatisfy({ $0.isFinite && abs($0) <= limit }) else { throw DrawingError.tooLarge(p.id) }
            guard p.w > 0, p.d > 0, p.h > 0, p.shape?.fits(w: p.w, d: p.d, h: p.h) ?? true else { throw DrawingError.invalidPart(p.id) }
        }
    }
}

public enum ViewKind: String, Codable, Sendable, CaseIterable {
    case front, back, top, left, right, iso, perspective
}

public struct ViewSpec: Codable, Sendable, Equatable {
    public var kind: ViewKind
    public var azimuth: Double
    public var elevation: Double
    public var distance: Double?

    public static let isoElevation = 35.264

    public init(kind: ViewKind, azimuth: Double = 45, elevation: Double = ViewSpec.isoElevation, distance: Double? = nil) {
        self.kind = kind; self.azimuth = azimuth; self.elevation = elevation; self.distance = distance
    }

    enum CodingKeys: String, CodingKey { case kind, azimuth, elevation, distance }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(ViewKind.self, forKey: .kind)
        azimuth = try c.decodeIfPresent(Double.self, forKey: .azimuth) ?? 45
        elevation = try c.decodeIfPresent(Double.self, forKey: .elevation) ?? ViewSpec.isoElevation
        distance = try c.decodeIfPresent(Double.self, forKey: .distance)
    }
}

public struct Face2D: Sendable {
    public var poly: [CGPoint]
    public var partID: String
    public var normal: Int
    public init(poly: [CGPoint], partID: String, normal: Int) {
        self.poly = poly; self.partID = partID; self.normal = normal
    }
}

public enum Facing: Sendable {
    case top
    case side
    case front
    case ground
}

extension Face2D {
    public var facing: Facing {
        switch normal {
        case 4, 5: .top
        case 2, 3: .side
        case 0, 1: .front
        default: .ground
        }
    }
}

public enum ProjectionMethod: String, Codable, Sendable { case first, third }
