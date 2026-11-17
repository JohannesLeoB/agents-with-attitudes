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
    public static func drawing(_ zone: Zone, setup: DrawingSetup, library: [Cabinet] = []) -> SceneDrawing? {
        let boxes = boxes(zone, setup: setup, library: library)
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

    static func boxes(_ zone: Zone, setup: DrawingSetup, library: [Cabinet] = []) -> [SceneBox] {
        let segments = zone.parsed
        let heights = setup.elevation
        let rules = setup.carcass
        let depth = Double(heights.depth)
        guard depth > 0, !segments.isEmpty else { return [] }
        let plinth = Double(heights.plinth)
        let carcass = Double(heights.carcass)
        let worktop = Double(heights.worktop)
        let gap = max(rules.gap, 0)
        let setback = min(max(rules.plinthSetback, 0), depth)
        let overhang = max(rules.overhang, 0)
        var back: [SceneBox] = []
        var plinths: [SceneBox] = []
        var body: [SceneBox] = []
        var fronts: [SceneBox] = []
        var tops: [SceneBox] = []
        var inlays: [SceneBox] = []
        var run: (x: Double, width: Double)?
        func closeRun() {
            if let open = run, worktop > 0 {
                tops.append(SceneBox(x: open.x, y: -overhang, z: plinth + carcass, width: open.width, depth: depth + overhang, height: worktop))
            }
            run = nil
        }
        var x = 0.0
        for (index, segment) in segments.enumerated() {
            let width = Double(segment.width)
            let cabinet = segment.code.isEmpty ? nil : library.first { $0.code == segment.code }
            let mount = cabinet?.mount ?? .floor
            let deep = cabinet?.depth.map(Double.init) ?? depth
            let high = cabinet?.height.map(Double.init) ?? carcass
            let skin = min(max(rules.frontThickness, 0), deep)
            let base: Double
            let y: Double
            switch mount {
            case .floor, .tall:
                base = plinth
                y = 0
                if plinth > 0 { plinths.append(SceneBox(x: x, y: setback, z: 0, width: width, depth: max(deep - setback, 0), height: plinth)) }
            case .wall:
                base = rules.wallBottom > 0 ? rules.wallBottom : plinth + carcass + worktop
                y = depth - deep
            }
            if high > 0 {
                let shell = SceneBox(x: x, y: y + skin, z: base, width: width, depth: max(deep - skin, 0), height: high)
                if mount == .wall { back.append(shell) } else { body.append(shell) }
                let own = cabinet.map { Self.bands(of: $0.fronts) } ?? []
                let chosen = own.isEmpty ? Self.bands(segment, fits: zone.compartments(at: index), rules: rules) : own
                if skin > 0 {
                    for band in chosen {
                        let top = base + high * (1 - band.from)
                        let bottom = base + high * (1 - band.to)
                        let panel = SceneBox(x: x + gap / 2, y: y, z: bottom + gap / 2, width: max(width - gap, 0), depth: skin,
                                             height: max(top - bottom - gap, 0))
                        if mount == .wall { back.append(panel) } else { fronts.append(panel) }
                    }
                }
            }
            if mount == .floor {
                run = run.map { ($0.x, $0.width + width) } ?? (x, width)
                if segment.kind == .sink, let sink = rules.sink, worktop > 0, sink.width <= width {
                    inlays.append(SceneBox(x: x + (width - sink.width) / 2, y: sink.fromFront - overhang, z: plinth + carcass,
                                           width: sink.width, depth: sink.depth, height: worktop, flat: true))
                }
            } else {
                closeRun()
            }
            x += width
        }
        closeRun()
        return back + plinths + body + fronts + tops + inlays
    }

    static func bands(of fronts: [FrontBand]) -> [Band] {
        var start = 0.0
        return fronts.compactMap { front in
            defer { start += front.share }
            return front.kind == .open ? nil : Band(from: start, to: start + front.share)
        }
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
