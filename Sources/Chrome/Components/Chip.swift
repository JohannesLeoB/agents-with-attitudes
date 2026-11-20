import Design
import Shell
import SwiftUI

public struct Chip: View {
    @Environment(\.appearance) private var appearance
    let name: String
    let detail: String?
    let truncation: Text.TruncationMode
    let removeKey: String
    let onRemove: () -> Void

    public init(name: String, detail: String? = nil, truncation: Text.TruncationMode = .tail, removeKey: String, onRemove: @escaping () -> Void) {
        self.name = name
        self.detail = detail
        self.truncation = truncation
        self.removeKey = removeKey
        self.onRemove = onRemove
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            Text(verbatim: name)
                .lineLimit(1)
                .truncationMode(truncation)
                .font(.face(Tokens.TextSize.body))
                .foregroundStyle(appearance.color(\.ink))
            ChipRemove(help: appearance.text(removeKey), action: onRemove)
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(Tokens.Spacing.step4))
        .frame(minWidth: CGFloat(Tokens.Size.chipMinWidth), alignment: .leading)
        .frame(height: CGFloat(Tokens.Size.chipHeight))
        .ring(Capsule(), appearance.color(\.lineStrong))
        .help(Text(verbatim: detail ?? name))
    }
}
