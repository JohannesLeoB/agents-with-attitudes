import Design
import SwiftUI

public struct StageChip: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let inverted: Bool

    public init(label: Text, inverted: Bool = false) {
        self.label = label
        self.inverted = inverted
    }

    public var body: some View {
        label
            .designText(inverted ? \.onInverse : \.inkSecondary, size: Tokens.TextSize.small)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8 + Tokens.Spacing.step2))
            .frame(height: CGFloat(Tokens.Size.chipHeight))
            .background(Capsule().fill(appearance.color(inverted ? \.inverse : \.well)))
            .help(label)
    }
}
