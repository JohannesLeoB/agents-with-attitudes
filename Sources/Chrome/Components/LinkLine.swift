import Design
import Shell
import SwiftUI

public struct LinkLine: View {
    @Environment(\.appearance) private var appearance
    let face: MarkFace
    let title: String
    let meta: String?
    let inverted: Bool
    let lit: KeyPath<Colors, ColorValue>?
    let action: (() -> Void)?
    let hover: ((Bool) -> Void)?
    @State private var hovering = false

    public init(glyph: Icon, title: String, meta: String? = nil, action: (() -> Void)? = nil) {
        self.init(face: .icon(glyph), title: title, meta: meta, action: action)
    }

    public init(number: Int, title: String, meta: String? = nil, inverted: Bool = false, lit: KeyPath<Colors, ColorValue>? = nil,
                hover: ((Bool) -> Void)? = nil, action: (() -> Void)? = nil) {
        self.init(face: .text(String(number)), title: title, meta: meta, inverted: inverted, lit: lit, hover: hover, action: action)
    }

    private init(face: MarkFace, title: String, meta: String?, inverted: Bool = false, lit: KeyPath<Colors, ColorValue>? = nil,
                 hover: ((Bool) -> Void)? = nil, action: (() -> Void)?) {
        self.face = face
        self.title = title
        self.meta = meta
        self.inverted = inverted
        self.lit = lit
        self.hover = hover
        self.action = action
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        let row = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(spacing: Raster.markGap) {
            Mark(face, inverted: inverted)
            Text(verbatim: title)
                .designText(ink.primary, size: Tokens.TextSize.body)
                .underline(action != nil && hovering && lit == nil)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let meta {
                Text(verbatim: meta)
                    .designText(ink.tertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: Raster.row)
        .background(row.fill(lit.map { appearance.color($0) } ?? Color.clear).padding(.horizontal, -CGFloat(Tokens.Spacing.step4)))
        .contentShape(Rectangle())
        .onHover { inside in
            hovering = inside
            hover?(inside)
        }
        .onTapGesture { action?() }
        .pointerStyle(action == nil ? nil : .link)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(action == nil ? [] : .isLink)
    }
}
