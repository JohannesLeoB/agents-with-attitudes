import Foundation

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
