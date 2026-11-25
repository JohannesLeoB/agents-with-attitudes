import Foundation

public enum SketchSnap {
    public static func point(_ raw: SketchPoint, from start: SketchPoint?, ends: [SketchPoint], reach: Double, snapping: SketchSnapping,
                             catching share: Double = 0, upright: Bool) -> SketchPoint {
        if snapping.endpoints, let end = ends.filter({ $0.distance(to: raw) <= reach }).min(by: { $0.distance(to: raw) < $1.distance(to: raw) }) {
            return end
        }
        guard let start else { return SketchPoint(x: raw.x.rounded(), y: raw.y.rounded()) }
        var angle = atan2(raw.y - start.y, raw.x - start.x)
        var length = start.distance(to: raw)
        let step = upright ? 45 : snapping.angleStep
        if step > 0 {
            let unit = step * .pi / 180
            let held = (angle / unit).rounded() * unit
            let near = SketchPoint(x: start.x + cos(held) * length, y: start.y + sin(held) * length)
            if upright || near.distance(to: raw) <= reach || abs(angle - held) <= unit * share { angle = held }
        }
        if snapping.lengthStep > 0 { length = max(snapping.lengthStep, (length / snapping.lengthStep).rounded() * snapping.lengthStep) }
        return toward(start, angle: angle, length: length)
    }

    public static func toward(_ start: SketchPoint, angle: Double, length: Double) -> SketchPoint {
        SketchPoint(x: (start.x + cos(angle) * length).rounded(), y: (start.y + sin(angle) * length).rounded())
    }
}

public struct SketchCorner: Hashable, Sendable {
    public let point: SketchPoint
    public let degrees: Double
    public let bisector: SketchPoint
    public let walls: [String]
}

public enum SketchCorners {
    public static func corners(_ sketch: Sketch) -> [SketchCorner] {
        var arms: [SketchPoint: [(id: String, toward: SketchPoint)]] = [:]
        for stroke in sketch.strokes where stroke.kind == .line && stroke.length > 0 {
            arms[stroke.from, default: []].append((stroke.id, stroke.to))
            arms[stroke.to, default: []].append((stroke.id, stroke.from))
        }
        return arms.compactMap { point, ends in
            guard ends.count == 2 else { return nil }
            let first = unit(from: point, to: ends[0].toward)
            let second = unit(from: point, to: ends[1].toward)
            let dot = min(max(first.x * second.x + first.y * second.y, -1), 1)
            let middle = SketchPoint(x: first.x + second.x, y: first.y + second.y)
            let span = hypot(middle.x, middle.y)
            return SketchCorner(point: point, degrees: acos(dot) * 180 / .pi,
                                bisector: span > 0 ? SketchPoint(x: middle.x / span, y: middle.y / span) : SketchPoint(x: 0, y: 0),
                                walls: ends.map(\.id))
        }
    }

    private static func unit(from point: SketchPoint, to other: SketchPoint) -> SketchPoint {
        let span = point.distance(to: other)
        return span > 0 ? SketchPoint(x: (other.x - point.x) / span, y: (other.y - point.y) / span) : SketchPoint(x: 0, y: 0)
    }
}

public enum SketchEdit {
    public static func stretched(_ sketch: Sketch, at index: Int, to length: Double) -> Sketch {
        guard sketch.strokes.indices.contains(index) else { return sketch }
        let stroke = sketch.strokes[index]
        let current = stroke.length
        guard current > 0 else { return sketch }
        let old = stroke.to
        let end = SketchPoint(x: (stroke.from.x + (stroke.to.x - stroke.from.x) * length / current).rounded(),
                              y: (stroke.from.y + (stroke.to.y - stroke.from.y) * length / current).rounded())
        var moves = [old: end]
        for (position, other) in sketch.strokes.enumerated() where position != index && (other.from == old || other.to == old) {
            let far = other.from == old ? other.to : other.from
            guard far != stroke.from, moves[far] == nil else { continue }
            moves[far] = SketchPoint(x: far.x + end.x - old.x, y: far.y + end.y - old.y)
        }
        var next = sketch
        for position in next.strokes.indices {
            if let moved = moves[next.strokes[position].from] { next.strokes[position].from = moved }
            if let moved = moves[next.strokes[position].to] { next.strokes[position].to = moved }
        }
        return next
    }

    public static func calibrated(_ sketch: Sketch, measured: Double, real: Double) -> Sketch {
        guard measured > 0, real > 0 else { return sketch }
        let factor = real / measured
        var next = sketch
        for position in next.strokes.indices {
            next.strokes[position].from = SketchPoint(x: (next.strokes[position].from.x * factor).rounded(), y: (next.strokes[position].from.y * factor).rounded())
            next.strokes[position].to = SketchPoint(x: (next.strokes[position].to.x * factor).rounded(), y: (next.strokes[position].to.y * factor).rounded())
        }
        for position in next.marks.indices {
            next.marks[position].at = SketchPoint(x: (next.marks[position].at.x * factor).rounded(), y: (next.marks[position].at.y * factor).rounded())
        }
        for position in next.inks.indices {
            next.inks[position].points = next.inks[position].points.map { SketchPoint(x: $0.x * factor, y: $0.y * factor) }
            next.inks[position].widths = next.inks[position].widths.map { $0 * factor }
        }
        if var underlay = next.underlay, let scale = underlay.scale {
            underlay.scale = scale * factor
            underlay.calibrated = true
            next.underlay = underlay
        }
        return next
    }

    public static func turned(_ sketch: Sketch, at index: Int, to degrees: Double) -> Sketch {
        guard sketch.strokes.indices.contains(index) else { return sketch }
        let stroke = sketch.strokes[index]
        let end = SketchSnap.toward(stroke.from, angle: degrees * .pi / 180, length: stroke.length)
        let old = stroke.to
        var next = sketch
        for position in next.strokes.indices {
            if next.strokes[position].from == old { next.strokes[position].from = end }
            if next.strokes[position].to == old { next.strokes[position].to = end }
        }
        return next
    }
}

public enum SketchMount {
    /// Foot on the nearest wall within reach, turned so the symbol faces the pointer's side of that wall.
    public static func onWall(_ point: SketchPoint, sketch: Sketch, reach: Double, layers: Set<String>) -> (at: SketchPoint, angle: Double)? {
        guard let wall = sketch.strokes.filter({ $0.kind == .line && layers.contains($0.layer) })
            .map({ (stroke: $0, distance: $0.distance(to: point)) })
            .filter({ $0.distance <= reach })
            .min(by: { $0.distance < $1.distance })?.stroke else { return nil }
        let dx = wall.to.x - wall.from.x
        let dy = wall.to.y - wall.from.y
        let span = dx * dx + dy * dy
        guard span > 0 else { return nil }
        let along = min(max(((point.x - wall.from.x) * dx + (point.y - wall.from.y) * dy) / span, 0), 1)
        let foot = SketchPoint(x: wall.from.x + along * dx, y: wall.from.y + along * dy)
        var away = (x: point.x - foot.x, y: point.y - foot.y)
        if hypot(away.x, away.y) < 1e-6 { away = (x: -dy, y: dx) }
        return (foot, atan2(away.x, -away.y) * 180 / .pi)
    }
}
