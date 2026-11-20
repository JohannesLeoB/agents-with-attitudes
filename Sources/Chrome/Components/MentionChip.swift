import Design
import Shell
import SwiftUI

public struct MentionChip: View {
    @Environment(\.appearance) private var appearance
    let glyph: Icon
    let name: String
    let detail: String?
    let inverted: Bool
    let removeHelp: String?
    let onRemove: (() -> Void)?

    public init(glyph: Icon, name: String, detail: String? = nil, inverted: Bool = false, removeHelp: String? = nil,
                onRemove: (() -> Void)? = nil) {
        self.glyph = glyph
        self.name = name
        self.detail = detail
        self.inverted = inverted
        self.removeHelp = removeHelp
        self.onRemove = onRemove
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            Glyph.tiny(glyph)
                .foregroundStyle(appearance.color(ink.tertiary))
            Text(verbatim: name)
                .designText(ink.secondary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: CGFloat(Tokens.Size.mentionChipLabelMax), alignment: .leading)
                .fixedSize()
            if let onRemove {
                Button(action: onRemove) {
                    Glyph.tiny(.close)
                        .foregroundStyle(appearance.color(ink.tertiary))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(removeHelp.map { Text(verbatim: $0) } ?? Text(verbatim: name))
                .accessibilityLabel(removeHelp.map { Text(verbatim: $0) } ?? Text(verbatim: name))
            }
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(onRemove == nil ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Size.mentionChipHeight))
        .background(Capsule().fill(appearance.color(inverted ? \.inverseField : \.well)))
        .help(Text(verbatim: detail.map { $0.isEmpty ? name : appearance.format("shell.join.pair", name, $0) } ?? name))
    }
}
