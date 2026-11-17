import Design
import Shell
import SwiftUI

public struct LayerLine: View {
    @Environment(\.appearance) private var appearance
    let tone: Color
    let name: Text
    let count: String?
    let visible: Bool
    let help: String
    let toggle: () -> Void

    public init(tone: Color, name: Text, count: String? = nil, visible: Bool, help: String, toggle: @escaping () -> Void) {
        self.tone = tone
        self.name = name
        self.count = count
        self.visible = visible
        self.help = help
        self.toggle = toggle
    }

    public var body: some View {
        let dot = CGFloat(Tokens.Size.layerDot)
        HStack(spacing: CGFloat(Tokens.Spacing.step8 + Tokens.Spacing.step2)) {
            Circle().fill(tone).frame(width: dot, height: dot)
            name
                .designText(\.ink, size: Tokens.TextSize.body)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(name)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let count { Counter(value: count) }
            SymbolButton(help: help, glyph: visible ? .eye : .eyeOff, tone: \.inkSecondary, ringed: false, hover: .fill, action: toggle)
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step12))
        .padding(.trailing, CGFloat(Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Size.rowHeight))
        .opacity(visible ? 1 : Tokens.Opacity.layerHidden)
        .animation(appearance.ease(Tokens.Duration.toggle), value: visible)
        .accessibilityElement(children: .contain)
    }
}
