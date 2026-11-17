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
            Color.clear.frame(width: CGFloat(Tokens.Size.treeIndent * Double(level)), height: 0)
            Group {
                if let open {
                    Glyph(.chevron, size: Tokens.Spacing.step12, stroke: SheetValues.smallIconStroke)
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
                }
            }
            .frame(width: CGFloat(Tokens.Spacing.step12))
            .foregroundStyle(appearance.color(\.inkTertiary))
            Glyph(glyph, size: Tokens.Spacing.step16)
                .foregroundStyle(appearance.color(faint ? \.inkTertiary : \.inkSecondary))
            label
                .designText(faint ? \.inkTertiary : \.ink, size: Tokens.TextSize.body)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(label)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let meta {
                meta
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) { trailing }
                .opacity(hovering ? 1 : 0)
                .allowsHitTesting(hovering)
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Spacing.step28))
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

extension TreeLine where Trailing == EmptyView {
    public init(level: Int, glyph: Icon, label: Text, meta: Text? = nil, open: Bool? = nil, faint: Bool = false,
                action: @escaping () -> Void = {}) {
        self.init(level: level, glyph: glyph, label: label, meta: meta, open: open, faint: faint, action: action) { EmptyView() }
    }
}
