import Design
import Shell
import SwiftUI

public struct LinkLine: View {
    @Environment(\.appearance) private var appearance
    let face: MarkFace
    let title: String
    let meta: String?
    let ink: InkSet
    let lit: KeyPath<Colors, ColorValue>?
    let action: (() -> Void)?
    let hover: ((Bool) -> Void)?
    @State private var hovering = false

    public init(glyph: Icon, title: String, meta: String? = nil, action: (() -> Void)? = nil) {
        self.init(face: .icon(glyph), title: title, meta: meta, action: action)
    }

    public init(number: Int, title: String, meta: String? = nil, ink: InkSet = .lane, lit: KeyPath<Colors, ColorValue>? = nil,
                hover: ((Bool) -> Void)? = nil, action: (() -> Void)? = nil) {
        self.init(face: .text(String(number)), title: title, meta: meta, ink: ink, lit: lit, hover: hover, action: action)
    }

    private init(face: MarkFace, title: String, meta: String?, ink: InkSet = .lane, lit: KeyPath<Colors, ColorValue>? = nil,
                 hover: ((Bool) -> Void)? = nil, action: (() -> Void)?) {
        self.face = face
        self.title = title
        self.meta = meta
        self.ink = ink
        self.lit = lit
        self.hover = hover
        self.action = action
    }

    public var body: some View {
        let reach = CGFloat(Tokens.Spacing.step4)
        let row = RoundedRectangle(cornerRadius: Raster.radius(at: Raster.markEdge - reach))
        HStack(spacing: Raster.markGap) {
            Mark(face, inverted: ink == .inverse)
            Text(verbatim: title)
                .designText(ink.primary)
                .underline(action != nil && hovering && lit == nil)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let meta {
                Text(verbatim: meta)
                    .designText(ink.tertiary, Tokens.TextStyle.caption)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: Raster.row)
        .background(row.fill(lit.map { appearance.color($0) } ?? Color.clear).padding(.horizontal, -reach))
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
