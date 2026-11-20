import Design
import Shell
import SwiftUI

public struct Disclosure<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let help: String
    let content: Content
    let action: () -> Void

    public init(open: Bool, help: String, @ViewBuilder content: () -> Content, action: @escaping () -> Void) {
        self.open = open
        self.help = help
        self.content = content()
        self.action = action
    }

    public var body: some View {
        PillButton(press: Tokens.Scale.pressRow, action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                content
                Glyph.small(.chevron)
                    .foregroundStyle(appearance.color(\.inkTertiary))
                    .rotationEffect(.radians(open ? .pi : 0))
            }
        }
        .padding(.leading, -CGFloat(Tokens.Spacing.step8))
        .help(Text(verbatim: help))
        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
    }
}
