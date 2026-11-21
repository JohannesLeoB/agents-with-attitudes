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

    func fit(_ box: CGRect) {
        guard size.width > 0 else { return }
        surface = surface.fitting(box, into: size, margin: Tokens.Spacing.step32)
    }

    func zoom(by factor: Double) {
        surface = surface.zoomed(by: factor, around: CGPoint(x: size.width / 2, y: size.height / 2))
    }

    /// Shows the box in the middle at the scale on hand, when it is not fully in sight.
    func reveal(_ box: CGRect) {
        guard size.width > 0 else { return }
        let corner = surface.view(box.origin)
        let shown = CGRect(x: corner.x, y: corner.y, width: box.width * surface.scale, height: box.height * surface.scale)
        guard !CGRect(origin: .zero, size: size).contains(shown) else { return }
        surface = surface.moved(by: CGSize(width: size.width / 2 - shown.midX, height: size.height / 2 - shown.midY))
    }

    func visible(_ box: CGRect) -> Bool {
        guard size.width > 0 else { return true }
        let corner = surface.view(box.origin)
        return CGRect(origin: .zero, size: size).intersects(CGRect(x: corner.x, y: corner.y, width: box.width * surface.scale, height: box.height * surface.scale))
    }
}

/// The surfaces of the Draws editors.
@MainActor
struct DrawsSurfaces {
    let sketch = SurfaceDesk()
    let board = SurfaceDesk()
}

extension Sketch {
    func bounds(underlay: CGRect?) -> CGRect {
        let drawn = ends.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
        return underlay.map { drawn.union($0) } ?? drawn
    }
}
