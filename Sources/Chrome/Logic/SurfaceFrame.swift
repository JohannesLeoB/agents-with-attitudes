import CoreGraphics
import Design

public struct SurfaceFrame: Equatable, Sendable {
    public var scale: Double
    public var origin: CGPoint

    public init(scale: Double = 0.1, origin: CGPoint = .zero) {
        self.scale = scale
        self.origin = origin
    }

    public func view(_ world: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + world.x * scale, y: origin.y + world.y * scale)
    }

    public func world(_ view: CGPoint) -> CGPoint {
        CGPoint(x: (view.x - origin.x) / scale, y: (view.y - origin.y) / scale)
    }

    public func moved(by delta: CGSize) -> SurfaceFrame {
        SurfaceFrame(scale: scale, origin: CGPoint(x: origin.x + delta.width, y: origin.y + delta.height))
    }

    public func zoomed(by factor: Double, around anchor: CGPoint) -> SurfaceFrame {
        let next = min(max(scale * factor, Tokens.Scale.drawingMin), Tokens.Scale.drawingMax)
        let held = world(anchor)
        return SurfaceFrame(scale: next, origin: CGPoint(x: anchor.x - held.x * next, y: anchor.y - held.y * next))
    }

    public func fitting(_ box: CGRect, into size: CGSize, margin: Double) -> SurfaceFrame {
        guard box.width > 0 || box.height > 0, size.width > margin * 2, size.height > margin * 2 else {
            return SurfaceFrame(scale: scale, origin: CGPoint(x: size.width / 2, y: size.height / 2))
        }
        let fit = min((size.width - margin * 2) / max(box.width, 1), (size.height - margin * 2) / max(box.height, 1))
        let next = min(max(fit, Tokens.Scale.drawingMin), Tokens.Scale.drawingMax)
        return SurfaceFrame(scale: next, origin: CGPoint(x: size.width / 2 - box.midX * next, y: size.height / 2 - box.midY * next))
    }

    public func gridStep(minimum spacing: Double) -> Double {
        var step = 1.0
        while step * scale < spacing {
            for factor in [2.0, 2.5, 2.0] where step * scale < spacing { step *= factor }
        }
        return step
    }
}
