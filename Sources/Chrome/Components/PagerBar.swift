import Design
import Shell
import SwiftUI

/// A small floating bar to step through a list: back, where one stands, forward.
public struct PagerBar: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let previousHelp: String
    let nextHelp: String
    let previous: () -> Void
    let next: () -> Void

    public init(label: Text, previousHelp: String, nextHelp: String, previous: @escaping () -> Void, next: @escaping () -> Void) {
        self.label = label
        self.previousHelp = previousHelp
        self.nextHelp = nextHelp
        self.previous = previous
        self.next = next
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            SymbolButton(help: previousHelp, glyph: .previous, action: previous)
            label
                .designText(\.inkSecondary, Tokens.TextStyle.caption)
                .monospacedDigit()
                .lineLimit(1)
            SymbolButton(help: nextHelp, glyph: .next, action: next)
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        .background(Capsule().fill(appearance.color(\.menu)))
        .overlay(Capsule().strokeBorder(appearance.color(\.line), lineWidth: CGFloat(Tokens.Size.hairline)))
    }
}
