import Foundation

public struct ScenePoint: Hashable, Sendable {
    public let x: Double
    public let y: Double
}

public enum SceneMarkKind: Sendable {
    case top
    case front
    case side
    case inlay
}

public struct SceneMark: Sendable {
    public let points: [ScenePoint]
    public let kind: SceneMarkKind
}

public struct SceneDrawing: Sendable {
    public var marks: [SceneMark] = []
    public var width = 0.0
    public var height = 0.0

    public init(marks: [SceneMark] = [], width: Double = 0, height: Double = 0) {
        self.marks = marks
        self.width = width
        self.height = height
    }
}

struct SceneBox {
    var x: Double
    var y: Double
    var z: Double
    var width: Double
    var depth: Double
    var height: Double
    var flat = false
}

public enum SceneEngine {
    public static func drawing(_ zone: Zone, setup: DrawingSetup) -> SceneDrawing? {
        let boxes = boxes(zone, setup: setup)
        guard !boxes.isEmpty else { return nil }
        let azimuth = setup.look.azimuth * .pi / 180
        let tilt = setup.look.tilt * .pi / 180
        func project(_ x: Double, _ y: Double, _ z: Double) -> ScenePoint {
            let far = -x * sin(azimuth) + y * cos(azimuth)
            return ScenePoint(x: x * cos(azimuth) + y * sin(azimuth), y: -(z * cos(tilt) + far * sin(tilt)))
        }
        var marks: [SceneMark] = []
        for box in boxes {
            let (x0, x1, y0, y1, z0, z1) = (box.x, box.x + box.width, box.y, box.y + box.depth, box.z, box.z + box.height)
            let top = [project(x0, y0, z1), project(x1, y0, z1), project(x1, y1, z1), project(x0, y1, z1)]
            if box.flat {
                marks.append(SceneMark(points: top, kind: .inlay))
                continue
            }
            marks.append(SceneMark(points: [project(x0, y0, z0), project(x1, y0, z0), project(x1, y0, z1), project(x0, y0, z1)], kind: .front))
            marks.append(SceneMark(points: [project(x1, y0, z0), project(x1, y1, z0), project(x1, y1, z1), project(x1, y0, z1)], kind: .side))
            marks.append(SceneMark(points: top, kind: .top))
        }
        let points = marks.flatMap(\.points)
        guard let left = points.map(\.x).min(), let right = points.map(\.x).max(),
              let top = points.map(\.y).min(), let bottom = points.map(\.y).max() else { return nil }
        let shifted = marks.map { mark in
            SceneMark(points: mark.points.map { ScenePoint(x: $0.x - left, y: $0.y - top) }, kind: mark.kind)
        }
        return SceneDrawing(marks: shifted, width: right - left, height: bottom - top)
    }

    static func boxes(_ zone: Zone, setup: DrawingSetup) -> [SceneBox] {
        let segments = zone.parsed
        let heights = setup.elevation
        let rules = setup.carcass
        let depth = Double(heights.depth)
        guard depth > 0, !segments.isEmpty else { return [] }
        let total = Double(zone.total)
        let plinth = Double(heights.plinth)
        let carcass = Double(heights.carcass)
        let worktop = Double(heights.worktop)
        let skin = min(max(rules.frontThickness, 0), depth)
        let gap = max(rules.gap, 0)
        var body: [SceneBox] = []
        var fronts: [SceneBox] = []
        var inlays: [SceneBox] = []
        if plinth > 0 {
            let setback = min(max(rules.plinthSetback, 0), depth)
            body.append(SceneBox(x: 0, y: setback, z: 0, width: total, depth: depth - setback, height: plinth))
        }
        var x = 0.0
        for (index, segment) in segments.enumerated() {
            let width = Double(segment.width)
            if carcass > 0 {
                body.append(SceneBox(x: x, y: skin, z: plinth, width: width, depth: depth - skin, height: carcass))
                if skin > 0 {
                    for band in bands(segment, fits: zone.compartments(at: index), rules: rules) {
                        let top = plinth + carcass * (1 - band.from)
                        let bottom = plinth + carcass * (1 - band.to)
                        fronts.append(SceneBox(x: x + gap / 2, y: 0, z: bottom + gap / 2, width: max(width - gap, 0), depth: skin,
                                               height: max(top - bottom - gap, 0)))
                    }
                }
            }
            if segment.kind == .sink, let sink = rules.sink, worktop > 0, sink.width <= width {
                inlays.append(SceneBox(x: x + (width - sink.width) / 2, y: sink.fromFront - rules.overhang, z: plinth + carcass,
                                       width: sink.width, depth: sink.depth, height: worktop, flat: true))
            }
            x += width
        }
        var boxes = body + fronts
        if worktop > 0 {
            let overhang = max(rules.overhang, 0)
            boxes.append(SceneBox(x: 0, y: -overhang, z: plinth + carcass, width: total, depth: depth + overhang, height: worktop))
        }
        return boxes + inlays
    }

    struct Band {
        let from: Double
        let to: Double
    }

    static func bands(_ segment: Segment, fits: [Compartment], rules: CarcassRules) -> [Band] {
        guard !fits.isEmpty else {
            return segment.kind == .drawers ? split(Band(from: 0, to: 1), shares: rules.shares(segment.count)) : [Band(from: 0, to: 1)]
        }
        let step = 1 / Double(fits.count)
        var found: [Band] = []
        for (index, fit) in fits.enumerated() {
            let band = Band(from: step * Double(index), to: step * Double(index + 1))
            switch fit.kind {
            case .drawer: found += split(band, shares: rules.shares(fit.count))
            case .open: break
            case .shelves, .appliance: found.append(band)
            }
        }
        return found
    }

    private static func split(_ band: Band, shares: [Double]) -> [Band] {
        var start = band.from
        return shares.map { share in
            let end = start + (band.to - band.from) * share
            defer { start = end }
            return Band(from: start, to: end)
        }
    }
}
