import Core
import Design
import Shell
import SwiftUI

public struct AttachmentChip<Glyph: View>: View {
    @Environment(\.appearance) private var appearance
    let name: String
    let size: String?
    let detail: String?
    let inverted: Bool
    let removeKey: String?
    let onRemove: (() -> Void)?
    let glyph: Glyph

    public init(name: String, size: String? = nil, detail: String? = nil, inverted: Bool = false, removeKey: String? = nil,
                onRemove: (() -> Void)? = nil, @ViewBuilder glyph: () -> Glyph) {
        self.name = name
        self.size = size
        self.detail = detail
        self.inverted = inverted
        self.removeKey = removeKey
        self.onRemove = onRemove
        self.glyph = glyph()
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            glyph
            HStack(spacing: 0) {
                Text(verbatim: FileName.stem(name))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(verbatim: FileName.suffix(name))
                    .lineLimit(1)
                    .fixedSize()
            }
            if let size, !size.isEmpty {
                Text(verbatim: size).foregroundStyle(appearance.color(ink.tertiary))
            }
            if let removeKey, let onRemove {
                ChipRemove(help: appearance.text(removeKey), tone: ink.tertiary, action: onRemove)
            }
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(ink.secondary))
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(onRemove == nil ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
        .frame(minWidth: CGFloat(Tokens.Size.chipMinWidth), alignment: .leading)
        .frame(height: CGFloat(Tokens.Size.chipHeight))
        .ring(Capsule(), appearance.color(ink.line))
        .help(Text(verbatim: detail ?? name))
    }
}
