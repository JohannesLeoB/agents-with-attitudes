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
