import Chrome
import Design
import Draws
import Observation
import SwiftUI

/// Zoom and position of one drawing surface, kept while the editor is switched.
@MainActor
@Observable
final class SurfaceDesk {
    var surface = SurfaceFrame()
    var size: CGSize = .zero
    var fitted = false
    /// What the surface shows, in world units, for fitting from outside.
    var content = CGRect.null

    func fit(_ box: CGRect) {
        guard size.width > 0 else { return }
        surface = surface.fitting(box, into: size, margin: Tokens.Spacing.step32)
    }

    func zoom(by factor: Double) {
        surface = surface.zoomed(by: factor, around: middle)
    }

    func turn(by delta: Double) {
        surface = surface.turned(by: delta, around: middle)
    }

    func straighten() {
        turn(by: -surface.angle)
    }

    /// The box at its own size in the middle: by default one world unit to one screen point.
    func actual(_ box: CGRect, scale: Double = 1) {
        let next = surface.zoomed(by: scale / surface.scale, around: middle)
        let shown = next.view(CGPoint(x: box.midX, y: box.midY))
        surface = next.moved(by: CGSize(width: middle.x - shown.x, height: middle.y - shown.y))
    }

    /// Shows the box in the middle at the scale on hand, when it is not fully in sight.
    func reveal(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        guard !CGRect(origin: .zero, size: size).contains(shown) else { return }
        surface = surface.moved(by: CGSize(width: middle.x - shown.midX, height: middle.y - shown.midY))
    }

    /// Brings the box to the middle, closer when it shows small.
    func focus(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        let wanted = min(size.width, size.height) / 4
        let largest = max(shown.width, shown.height, 1)
        let next = largest < wanted / 2 ? surface.zoomed(by: wanted / largest, around: middle) : surface
        let point = next.view(CGPoint(x: box.midX, y: box.midY))
        surface = next.moved(by: CGSize(width: middle.x - point.x, height: middle.y - point.y))
    }

    func visible(_ box: CGRect) -> Bool {
        guard size.width > 0 else { return true }
        return CGRect(origin: .zero, size: size).intersects(surface.view(box))
    }

    private var middle: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
}

/// The surfaces of the Draws editors.
@MainActor
struct DrawsSurfaces {
    let sketch = SurfaceDesk()
    let board = SurfaceDesk()
    let plan = SurfaceDesk()
    let overlay = SurfaceDesk()
}

extension Sketch {
    func bounds(underlay: CGRect?) -> CGRect {
        let drawn = ends.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
        return underlay.map { drawn.union($0) } ?? drawn
    }
}
