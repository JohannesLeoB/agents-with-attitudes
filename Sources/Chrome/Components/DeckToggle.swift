import Design
import Shell
import SwiftUI

public struct DeckToggle<Glyph: View>: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let alert: Bool
    let help: String
    let glyph: Glyph
    let action: () -> Void
    @State private var hovering = false

    public init(open: Bool, alert: Bool, help: String, @ViewBuilder glyph: () -> Glyph, action: @escaping () -> Void) {
        self.open = open
        self.alert = alert
        self.help = help
        self.glyph = glyph()
        self.action = action
    }

    public var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        Button(action: action) {
            glyph
                .frame(width: side, height: side)
                .foregroundStyle(appearance.color(hovering ? \.ink : \.inkTertiary))
                .ring(Capsule(), appearance.color(hovering ? \.inkTertiary : \.lineStrong))
                .overlay(alignment: .topTrailing) { if alert { DeckAlert() } }
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressButton))
        .help(Text(verbatim: help))
        .accessibilityLabel(Text(verbatim: help))
        .accessibilityAddTraits(open ? .isSelected : [])
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}
