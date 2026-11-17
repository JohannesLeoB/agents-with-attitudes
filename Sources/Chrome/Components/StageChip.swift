import Design
import SwiftUI

public struct StageChip: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let inverted: Bool
    let signal: Bool

    public init(label: Text, inverted: Bool = false, signal: Bool = false) {
        self.label = label
        self.inverted = inverted
        self.signal = signal
    }

    private var ink: KeyPath<Colors, ColorValue> {
        if signal { return \.signal }
        return inverted ? \.onInverse : \.inkSecondary
    }

    public var body: some View {
        label
            .designText(ink, size: Tokens.TextSize.small)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CGFloat(Tokens.Spacing.step10))
            .frame(height: CGFloat(Tokens.Size.chipHeight))
            .background(Capsule().fill(appearance.color(inverted ? \.inverse : \.well)))
            .help(label)
    }
}
