import Design
import SwiftUI

public struct HintBubble: View {
    @Environment(\.appearance) private var appearance
    let text: Text

    public init(_ text: Text) {
        self.text = text
    }

    public var body: some View {
        text
            .typeStyle(Tokens.TextStyle.caption)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CGFloat(Tokens.Spacing.step12))
            .frame(height: CGFloat(Tokens.Size.chipHeight))
            .foregroundStyle(appearance.color(\.onInverse))
            .background(Capsule().fill(appearance.color(\.inverse)))
            .allowsHitTesting(false)
    }
}
