import CoreGraphics
import Design

/// How the world lies on a drawing surface: its scale, where its origin sits and how far the view is turned.
public struct SurfaceFrame: Equatable, Sendable {
    public var scale: Double
    public var origin: CGPoint
    /// Turn of the view in radians, clockwise on screen.
    public var angle: Double

    public init(scale: Double = 0.1, origin: CGPoint = .zero, angle: Double = 0) {
        self.scale = scale
        self.origin = origin
        self.angle = angle
    }

    public func view(_ world: CGPoint) -> CGPoint {
        let turned = turn(world)
        return CGPoint(x: origin.x + turned.x * scale, y: origin.y + turned.y * scale)
    }

    public func world(_ view: CGPoint) -> CGPoint {
        Self.rotate(CGPoint(x: (view.x - origin.x) / scale, y: (view.y - origin.y) / scale), by: -angle)
    }

    /// A direction of the world as it shows on screen.
    public func turn(_ direction: CGPoint) -> CGPoint {
        Self.rotate(direction, by: angle)
    }

    /// The upright box on screen that holds a world box.
    public func view(_ box: CGRect) -> CGRect {
        let corners = [CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY), CGPoint(x: box.minX, y: box.maxY),
                       CGPoint(x: box.maxX, y: box.maxY)].map(view)
        let xs = corners.map(\.x)
        let ys = corners.map(\.y)
        return CGRect(x: xs.min() ?? 0, y: ys.min() ?? 0, width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
    }

    public func moved(by delta: CGSize) -> SurfaceFrame {
        SurfaceFrame(scale: scale, origin: CGPoint(x: origin.x + delta.width, y: origin.y + delta.height), angle: angle)
    }

    public func zoomed(by factor: Double, around anchor: CGPoint) -> SurfaceFrame {
        held(world(anchor), at: anchor, scale: min(max(scale * factor, Tokens.Scale.drawingMin), Tokens.Scale.drawingMax), angle: angle)
    }

    public func turned(by delta: Double, around anchor: CGPoint) -> SurfaceFrame {
        held(world(anchor), at: anchor, scale: scale, angle: angle + delta)
    }

    /// The turn caught on the nearest quarter when it lies within reach.
    public func squared(within reach: Double, around anchor: CGPoint) -> SurfaceFrame {
        let quarter = Double.pi / 2
        let nearest = (angle / quarter).rounded() * quarter
        guard nearest != angle, abs(angle - nearest) <= reach else { return self }
        return held(world(anchor), at: anchor, scale: scale, angle: nearest)
    }

    public func fitting(_ box: CGRect, into size: CGSize, margin: Double) -> SurfaceFrame {
        guard box.width > 0 || box.height > 0, size.width > margin * 2, size.height > margin * 2 else {
            return SurfaceFrame(scale: scale, origin: CGPoint(x: size.width / 2, y: size.height / 2), angle: angle)
        }
        let upright = SurfaceFrame(scale: 1, origin: .zero, angle: angle).view(box)
        let fit = min((size.width - margin * 2) / max(upright.width, 1), (size.height - margin * 2) / max(upright.height, 1))
        let next = min(max(fit, Tokens.Scale.drawingMin), Tokens.Scale.drawingMax)
        return held(CGPoint(x: box.midX, y: box.midY), at: CGPoint(x: size.width / 2, y: size.height / 2), scale: next, angle: angle)
    }

    public func gridStep(minimum spacing: Double) -> Double {
        var step = 1.0
        while step * scale < spacing {
            for factor in [2.0, 2.5, 2.0] where step * scale < spacing { step *= factor }
        }
        return step
    }

    /// The frame that shows the world point at the view point.
    private func held(_ world: CGPoint, at view: CGPoint, scale: Double, angle: Double) -> SurfaceFrame {
        let turned = Self.rotate(world, by: angle)
        return SurfaceFrame(scale: scale, origin: CGPoint(x: view.x - turned.x * scale, y: view.y - turned.y * scale), angle: angle)
    }

    private static func rotate(_ point: CGPoint, by angle: Double) -> CGPoint {
        guard angle != 0 else { return point }
        return CGPoint(x: point.x * cos(angle) - point.y * sin(angle), y: point.x * sin(angle) + point.y * cos(angle))
    }
}
