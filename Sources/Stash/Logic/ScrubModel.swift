import CoreGraphics
import Core
import Design
import Foundation

public enum ScrubModel {
    public static func delta(dx: CGFloat, pixelsPerStep: CGFloat = CGFloat(Tokens.Size.dragStep), curve: Double = Tokens.Ratio.dragAcceleration) -> Int {
        guard pixelsPerStep > 0 else { return 0 }
        let steps = abs(Double(dx)) / Double(pixelsPerStep)
        guard steps >= 1 else { return 0 }
        let scaled = Int(pow(steps, curve).rounded(.down))
        return dx < 0 ? -scaled : scaled
    }

    public static func constrained(_ delta: Int, current: Int, lower: Int = 0) -> Int {
        max(current + delta, lower) - current
    }
}
