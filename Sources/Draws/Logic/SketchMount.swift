import Foundation

public enum SketchMount {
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
