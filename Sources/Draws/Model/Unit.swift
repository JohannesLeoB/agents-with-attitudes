import Foundation

typealias Vec = (Double, Double, Double)

func axisValue(_ v: Vec, _ axis: Int) -> Double { axis == 0 ? v.0 : (axis == 1 ? v.1 : v.2) }

public enum TurnAxis: String, Sendable { case x, y, z }

public struct SpacePoint: Hashable, Sendable {
    public var x: Double, y: Double, z: Double
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
}

public struct Turn: Hashable, Sendable {
    public var pivot: SpacePoint
    public var axis: TurnAxis
    public var deg: Double
    public init(pivot: SpacePoint, axis: TurnAxis, deg: Double) { self.pivot = pivot; self.axis = axis; self.deg = deg }

    func tilt(_ v: Vec) -> Vec {
        let t = deg * .pi / 180, c = cos(t), s = sin(t)
        switch axis {
        case .x: return (v.0, c * v.1 - s * v.2, s * v.1 + c * v.2)
        case .y: return (c * v.0 + s * v.2, v.1, c * v.2 - s * v.0)
        case .z: return (c * v.0 - s * v.1, s * v.0 + c * v.1, v.2)
        }
    }

    func spin(_ p: Vec) -> Vec {
        let r = tilt((p.0 - pivot.x, p.1 - pivot.y, p.2 - pivot.z))
        return (pivot.x + r.0, pivot.y + r.1, pivot.z + r.2)
    }
}

public enum UnitKind: String, Sendable, CaseIterable { case drawer, pullout, door, flap, fixed }

public enum Motion: Hashable, Sendable {
    case slide(dx: Double, dy: Double, dz: Double)
    case hinge(pivot: SpacePoint, axis: TurnAxis, degrees: Double)
}

public struct Unit: Hashable, Sendable {
    public var id: String
    public var kind: UnitKind
    public var front: [String]
    public var body: [String]
    public var motion: Motion
    public init(id: String, kind: UnitKind, front: [String], body: [String] = [], motion: Motion) {
        self.id = id; self.kind = kind; self.front = front; self.body = body; self.motion = motion
    }
}
