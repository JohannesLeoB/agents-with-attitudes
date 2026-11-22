import SwiftUI

public extension View {
    /// The four arrow keys as one step direction (dx, dy in -1, 0, 1); shift makes the step ten times larger.
    func onArrows(_ action: @escaping (_ dx: Double, _ dy: Double, _ step: Double, _ press: KeyPress) -> KeyPress.Result) -> some View {
        onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: .down) { press in
            let step = press.modifiers.contains(.shift) ? 10.0 : 1.0
            return switch press.key {
            case .leftArrow: action(-1, 0, step, press)
            case .rightArrow: action(1, 0, step, press)
            case .upArrow: action(0, -1, step, press)
            default: action(0, 1, step, press)
            }
        }
    }
}
