import Design
import Shell
import SwiftUI

public struct TreeLine<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let level: Int
    let glyph: Icon
    let label: Text
    let meta: Text?
    let open: Bool?
    let faint: Bool
    let action: () -> Void
    let trailing: Trailing
    @State private var hovering = false

    public init(level: Int, glyph: Icon, label: Text, meta: Text? = nil, open: Bool? = nil, faint: Bool = false,
                action: @escaping () -> Void = {}, @ViewBuilder trailing: () -> Trailing) {
        self.level = level
        self.glyph = glyph
        self.label = label
        self.meta = meta
        self.open = open
        self.faint = faint
        self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Color.clear.frame(width: Raster.indent(level), height: 0)
            Group {
                if let open {
                    Glyph(.chevron, size: Tokens.Size.iconSmall, stroke: Tokens.Size.iconSmallStroke)
                        .rotationEffect(.radians(open ? 0 : -.pi / 2))
                        .animation(appearance.ease(Tokens.Duration.expand), value: open)
                }
            }
            .frame(width: CGFloat(Tokens.Size.iconSmall))
            .foregroundStyle(appearance.color(\.inkTertiary))
            Glyph(glyph, size: Tokens.Size.iconBox)
                .foregroundStyle(appearance.color(faint ? \.inkTertiary : \.inkSecondary))
            label
                .designText(faint ? \.inkTertiary : \.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(label)
                .frame(maxWidth: .infinity, alignment: .leading)
            ZStack(alignment: .trailing) {
                if let meta {
                    meta
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        .opacity(hovering ? 0 : 1)
                }
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) { trailing }
                    .opacity(hovering ? 1 : 0)
                    .allowsHitTesting(hovering)
            }
        }
        .padding(.horizontal, Raster.rowInset)
        .frame(maxWidth: .infinity, minHeight: Raster.row, maxHeight: Raster.row)
        .background(shape.fill(hovering ? appearance.color(\.hover) : Color.clear))
        .contentShape(shape)
        .onTapGesture { action() }
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}
