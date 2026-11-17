import Foundation

public struct ScenePoint: Hashable, Sendable {
    public let x: Double
    public let y: Double
}

public enum SceneMarkKind: Sendable {
    case top
    case front
    case side
    case line
}

public struct SceneMark: Sendable {
    public let points: [ScenePoint]
    public let kind: SceneMarkKind
}

public struct SceneDrawing: Sendable {
    public var marks: [SceneMark] = []
    public var width = 0.0
    public var height = 0.0
}

struct SceneBox {
    var x: Double
    var z: Double
    var width: Double
    var depth: Double
    var height: Double
    var splits: [Double] = []
}

public enum SceneEngine {
    public static func drawing(_ zone: Zone, elevation: Elevation, look: Look) -> SceneDrawing? {
        let boxes = boxes(zone, elevation: elevation)
        guard !boxes.isEmpty else { return nil }
        let azimuth = look.azimuth * .pi / 180
        let tilt = look.tilt * .pi / 180
        func project(_ x: Double, _ y: Double, _ z: Double) -> ScenePoint {
            let far = -x * sin(azimuth) + y * cos(azimuth)
            return ScenePoint(x: x * cos(azimuth) + y * sin(azimuth), y: -(z * cos(tilt) + far * sin(tilt)))
        }
        var marks: [SceneMark] = []
        for box in boxes {
            let (x0, x1, z0, z1, d) = (box.x, box.x + box.width, box.z, box.z + box.height, box.depth)
            marks.append(SceneMark(points: [project(x0, 0, z0), project(x1, 0, z0), project(x1, 0, z1), project(x0, 0, z1)], kind: .front))
            marks.append(SceneMark(points: [project(x1, 0, z0), project(x1, d, z0), project(x1, d, z1), project(x1, 0, z1)], kind: .side))
            marks.append(SceneMark(points: [project(x0, 0, z1), project(x1, 0, z1), project(x1, d, z1), project(x0, d, z1)], kind: .top))
            for split in box.splits {
                let z = z1 - split * box.height
                marks.append(SceneMark(points: [project(x0, 0, z), project(x1, 0, z)], kind: .line))
            }
        }
        let points = marks.flatMap(\.points)
        guard let left = points.map(\.x).min(), let right = points.map(\.x).max(),
              let top = points.map(\.y).min(), let bottom = points.map(\.y).max() else { return nil }
        let shifted = marks.map { mark in
            SceneMark(points: mark.points.map { ScenePoint(x: $0.x - left, y: $0.y - top) }, kind: mark.kind)
        }
        return SceneDrawing(marks: shifted, width: right - left, height: bottom - top)
    }

    static func boxes(_ zone: Zone, elevation: Elevation) -> [SceneBox] {
        let segments = zone.parsed
        let depth = Double(elevation.depth)
        guard depth > 0, !segments.isEmpty else { return [] }
        let total = Double(zone.total)
        let plinth = Double(elevation.plinth)
        let carcass = Double(elevation.carcass)
        var boxes: [SceneBox] = []
        if plinth > 0 { boxes.append(SceneBox(x: 0, z: 0, width: total, depth: depth, height: plinth)) }
        var x = 0.0
        for (index, segment) in segments.enumerated() {
            let width = Double(segment.width)
            if carcass > 0 {
                boxes.append(SceneBox(x: x, z: plinth, width: width, depth: depth, height: carcass,
                                      splits: splits(segment, fits: zone.compartments(at: index))))
            }
            x += width
        }
        if elevation.worktop > 0 {
            boxes.append(SceneBox(x: 0, z: plinth + carcass, width: total, depth: depth, height: Double(elevation.worktop)))
        }
        return boxes
    }

    static func splits(_ segment: Segment, fits: [Compartment]) -> [Double] {
        guard !fits.isEmpty else {
            return segment.kind == .drawers ? even(max(segment.count, 1), from: 0, span: 1) : []
        }
        let band = 1 / Double(fits.count)
        var found: [Double] = []
        for (index, fit) in fits.enumerated() {
            let start = band * Double(index)
            if index > 0 { found.append(start) }
            if fit.kind == .drawer { found += even(max(fit.count, 1), from: start, span: band) }
        }
        return found
    }

    private static func even(_ count: Int, from start: Double, span: Double) -> [Double] {
        guard count > 1 else { return [] }
        return (1..<count).map { start + span * Double($0) / Double(count) }
    }
}
