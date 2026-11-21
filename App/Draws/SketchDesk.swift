import Chrome
import Design
import Draws
import Observation
import SwiftUI

@MainActor
@Observable
final class SketchDesk {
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

    static func bounds(_ sketch: Sketch, underlay: CGRect?) -> CGRect {
        let drawn = sketch.ends.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
        return underlay.map { drawn.union($0) } ?? drawn
    }
}
