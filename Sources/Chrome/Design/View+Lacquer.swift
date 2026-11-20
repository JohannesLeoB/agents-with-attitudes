import Design
import Shell
import SwiftUI

private struct Lacquer: ViewModifier {
    @Environment(\.appearance) private var appearance
    let shape: UnevenRoundedRectangle
    let step: StackStep?
    let drop: Bool
    let shown: Bool
    let up: Bool

    func body(content: Content) -> some View {
        let line = CGFloat(Tokens.Size.hairline)
        let gloss = step.map { appearance.paint($0.gloss) } ?? appearance.color(\.stackGlossFront)
        let seam = step.map { appearance.paint($0.seam) } ?? appearance.color(\.stackSeamFront)
        content
            .overlay(alignment: up ? .top : .bottom) {
                Rectangle().fill(shown ? gloss : Color.clear).frame(height: line)
            }
            .clipShape(shape)
            .background {
                ZStack {
                    Color.clear.shadowLayers(shape, \.stackDrop, shown: drop && shown, flipped: !up)
                    shape.fill(shown ? seam : Color.clear).offset(y: up ? -line : line)
                }
            }
    }
}

extension View {
    public func lacquer(_ shape: UnevenRoundedRectangle, step: StackStep?, drop: Bool, shown: Bool = true, up: Bool = false) -> some View {
        modifier(Lacquer(shape: shape, step: step, drop: drop, shown: shown, up: up))
    }
}
