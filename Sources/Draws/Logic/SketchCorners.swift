import Foundation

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
