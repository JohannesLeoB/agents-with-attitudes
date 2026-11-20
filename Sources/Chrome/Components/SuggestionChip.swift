import Design
import Shell
import SwiftUI

public struct SuggestionChip: View {
    @Environment(\.appearance) private var appearance
    let label: String
    let glyph: Icon
    let ink: InkSet
    let action: () -> Void
    @State private var hovering = false

    public init(label: String, glyph: Icon = .forward, ink: InkSet = .lane, action: @escaping () -> Void) {
        self.label = label
        self.glyph = glyph
        self.ink = ink
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step6)) {
                Glyph.small(glyph)
                    .foregroundStyle(appearance.color(ink.tertiary))
                Text(verbatim: label)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .typeStyle(Tokens.TextStyle.caption)
            .foregroundStyle(appearance.color(hovering ? ink.primary : ink.secondary))
            .padding(.leading, CGFloat(Tokens.Spacing.step8))
            .padding(.trailing, CGFloat(Tokens.Spacing.step12))
            .frame(height: CGFloat(Tokens.Size.suggestionHeight))
            .ring(Capsule(), appearance.color(hovering ? ink.tertiary : ink.line))
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressButton))
        .help(Text(verbatim: label))
        .accessibilityLabel(Text(verbatim: label))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}
