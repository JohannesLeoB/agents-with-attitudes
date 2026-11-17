import AppKit
import Chrome
import Design
import Shell
import SwiftUI

struct SettingsValue: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    var tone: KeyPath<Colors, ColorValue> = \.inkSecondary
    var compact = false

    var body: some View {
        text
            .lineLimit(1)
            .truncationMode(.tail)
            .help(text)
            .font(.face(compact ? SheetValues.compactValueSize : Tokens.TextSize.body))
            .foregroundStyle(appearance.color(tone))
    }
}

struct BlockHead: View {
    @Environment(\.appearance) private var appearance
    private let key: String?
    private let text: Text?

    init(key: String) {
        self.key = key
        text = nil
    }

    init(text: Text) {
        key = nil
        self.text = text
    }

    var body: some View {
        SectionHead(text: text ?? appearance.text(key ?? ""))
            .padding(.horizontal, Raster.listInset)
    }
}

struct BlockNote: View {
    @Environment(\.appearance) private var appearance
    let text: Text

    var body: some View {
        text
            .typeStyle(Tokens.TextStyle.caption)
            .foregroundStyle(appearance.color(\.inkTertiary))
            .lineHeight(Tokens.TextStyle.caption.lineHeight, size: Tokens.TextStyle.caption.size)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RowPill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(width: CGFloat(Tokens.Size.confirmPillWidth), alignment: .trailing)
            .padding(.trailing, -CGFloat(Tokens.Size.confirmPillOffset))
    }
}

extension View {
    func rowPill() -> some View {
        modifier(RowPill())
    }
}
