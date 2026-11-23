import Design
import Shell
import SwiftUI

/// A library entry drawn from a vector path, as in a symbol palette: figure on top, name below.
public struct SymbolTile: View {
    @Environment(\.appearance) private var appearance
    let path: IconPath
    let title: Text
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    public init(path: IconPath, title: Text, selected: Bool, action: @escaping () -> Void) {
        self.path = path
        self.title = title
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous)
        let glyph = CGFloat(Tokens.Size.symbolTileGlyph)
        VStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            GlyphOutline(icon: path)
                .stroke(style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.segmentStroke), lineCap: .round, lineJoin: .round))
                .foregroundStyle(appearance.color(selected ? \.onInverse : \.ink))
                .frame(width: glyph, height: glyph)
            title
                .designText(selected ? \.onInverse : \.inkSecondary, Tokens.TextStyle.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .multilineTextAlignment(.center)
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
        .ring(shape, hovering && !selected ? appearance.color(\.lineStrong) : nil)
        .contentShape(shape)
        .onTapGesture(perform: action)
        .onHover { hovering = $0 }
        .help(title)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
