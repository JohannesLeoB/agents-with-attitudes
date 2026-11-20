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
        .font(.face(Tokens.TextSize.small))
        .foregroundStyle(appearance.color(ink.secondary))
        .padding(.leading, CGFloat(Tokens.Spacing.step8))
        .padding(.trailing, CGFloat(onRemove == nil ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
        .frame(minWidth: CGFloat(Tokens.Size.chipMinWidth), alignment: .leading)
        .frame(height: CGFloat(Tokens.Size.chipHeight))
        .ring(Capsule(), appearance.color(ink.line))
        .help(Text(verbatim: detail ?? name))
    }
}

public enum FileName {
    public static func suffix(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        let suffix = name[dot...]
        return suffix.count > 1 && suffix.count <= Tokens.Count.fileSuffixMax && !suffix.contains(" ") ? String(suffix) : ""
    }

    public static func stem(_ name: String) -> String {
        String(name.dropLast(suffix(name).count))
    }
}

struct ChipRemove: View {
    @Environment(\.appearance) private var appearance
    let help: Text
    var tone: KeyPath<Colors, ColorValue> = \.inkTertiary
    let action: () -> Void

    var body: some View {
        let side = CGFloat(Tokens.Size.iconBox)
        Button(action: action) {
            Glyph.tiny(.close)
                .foregroundStyle(appearance.color(tone))
                .frame(width: side, height: side)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

public struct ChipWrapLayout: Layout {
    let gap: CGFloat

    public init(gap: CGFloat) {
        self.gap = gap
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let rows = arrange(subviews, width: limit ?? .infinity)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        return CGSize(width: limit ?? rows.map(\.width).max() ?? 0, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(item.size))
                x += item.size.width + gap
            }
        }
    }

    private func fitted(_ subview: LayoutSubview, width: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        return ideal.width > width ? subview.sizeThatFits(ProposedViewSize(width: width, height: ideal.height)) : ideal
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [WrapRow] {
        var rows: [WrapRow] = []
        var current = WrapRow(y: 0)
        for index in subviews.indices {
            let size = fitted(subviews[index], width: width)
            let next = current.items.isEmpty ? size.width : current.width + gap + size.width
            if next > width && !current.items.isEmpty {
                rows.append(current)
                current = WrapRow(y: current.y + current.height + gap)
            }
            current.width = current.items.isEmpty ? size.width : current.width + gap + size.width
            current.height = max(current.height, size.height)
            current.items.append(WrapItem(index: index, size: size))
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}

private struct WrapItem {
    let index: Int
    let size: CGSize
}

private struct WrapRow {
    let y: CGFloat
    var width: CGFloat = 0
    var height: CGFloat = 0
    var items: [WrapItem] = []
}

public struct Disclosure<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let help: String
    let content: Content
    let action: () -> Void

    public init(open: Bool, help: String, @ViewBuilder content: () -> Content, action: @escaping () -> Void) {
        self.open = open
        self.help = help
        self.content = content()
        self.action = action
    }

    public var body: some View {
        PillButton(press: Tokens.Scale.pressRow, action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                content
                Glyph.small(.chevron)
                    .foregroundStyle(appearance.color(\.inkTertiary))
                    .rotationEffect(.radians(open ? .pi : 0))
            }
        }
        .padding(.leading, -CGFloat(Tokens.Spacing.step8))
        .help(Text(verbatim: help))
        .animation(appearance.ease(Tokens.Duration.chevron), value: open)
    }
}
