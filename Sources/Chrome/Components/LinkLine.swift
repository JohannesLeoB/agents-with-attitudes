import Design
import Shell
import SwiftUI

public struct LinkLine: View {
    @Environment(\.appearance) private var appearance
    let glyph: Icon
    let title: String
    let meta: String?
    let action: (() -> Void)?
    @State private var hovering = false

    public init(glyph: Icon, title: String, meta: String? = nil, action: (() -> Void)? = nil) {
        self.glyph = glyph
        self.title = title
        self.meta = meta
        self.action = action
    }

    public var body: some View {
        HStack(spacing: Raster.markGap) {
            Mark(.icon(glyph))
            Text(verbatim: title)
                .designText(\.ink, size: Tokens.TextSize.body)
                .underline(action != nil && hovering)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let meta {
                Text(verbatim: meta)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: Raster.row)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { action?() }
        .pointerStyle(action == nil ? nil : .link)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(action == nil ? [] : .isLink)
    }
}
