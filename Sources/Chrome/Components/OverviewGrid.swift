import Design
import Shell
import SwiftUI

public enum OverviewMark {
    case text(String)
    case icon(Icon)
}

public struct OverviewCommand: Identifiable {
    public let id: String
    let help: String
    let icon: Icon
    let tone: KeyPath<Colors, ColorValue>
    let run: () -> Void

    public init(id: String, help: String, icon: Icon, tone: KeyPath<Colors, ColorValue>, run: @escaping () -> Void) {
        self.id = id
        self.help = help
        self.icon = icon
        self.tone = tone
        self.run = run
    }
}

public struct OverviewEntry: Identifiable {
    public let id: String
    let mark: OverviewMark
    let title: Text
    let date: Text
    let unread: Bool
    let subject: String
    let preview: String
    let tag: Text?
    let current: Bool
    let close: (() -> Void)?
    let commands: [OverviewCommand]
    let choose: () -> Void

    public init(id: String, mark: OverviewMark, title: Text, date: Text, unread: Bool, subject: String, preview: String, tag: Text? = nil,
                current: Bool, close: (() -> Void)? = nil, commands: [OverviewCommand] = [], choose: @escaping () -> Void) {
        self.id = id
        self.mark = mark
        self.title = title
        self.date = date
        self.unread = unread
        self.subject = subject
        self.preview = preview
        self.tag = tag
        self.current = current
        self.close = close
        self.commands = commands
        self.choose = choose
    }
}

public struct OverviewGroup: Identifiable {
    public let id: String
    let label: Text?
    let entries: [OverviewEntry]

    public init(id: String, label: Text?, entries: [OverviewEntry]) {
        self.id = id
        self.label = label
        self.entries = entries
    }
}

public struct OverviewGrid: View {
    let groups: [OverviewGroup]
    let size: OverviewSize
    let hot: String?
    let still: Bool
    let aim: (String?) -> Void
    let more: (() -> Void)?

    public init(entries: [OverviewEntry], size: OverviewSize, hot: String?, still: Bool = false, aim: @escaping (String?) -> Void,
                more: (() -> Void)? = nil) {
        self.init(groups: [OverviewGroup(id: "", label: nil, entries: entries)], size: size, hot: hot, still: still, aim: aim, more: more)
    }

    public init(groups: [OverviewGroup], size: OverviewSize, hot: String?, still: Bool = false, aim: @escaping (String?) -> Void,
                more: (() -> Void)? = nil) {
        self.groups = groups
        self.size = size
        self.hot = hot
        self.still = still
        self.aim = aim
        self.more = more
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(size.tileMinWidth)), spacing: CGFloat(Tokens.Spacing.step8), alignment: .top)],
                      spacing: CGFloat(Tokens.Spacing.step8)) {
                ForEach(groups) { group in
                    Section {
                        ForEach(Array(group.entries.enumerated()), id: \.element.id) { index, entry in
                            OverviewTile(entry: entry, index: index, size: size, hot: hot == entry.id,
                                         dimmed: hot != nil && hot != entry.id, still: still, aim: aim)
                        }
                    } header: {
                        if let label = group.label { OverviewGroupHead(label: label) }
                    }
                }
            }
            .padding(CGFloat(Tokens.Spacing.step8))
        }
        .loadsAhead { more?() }
    }
}

public struct OverviewGroupHead: View {
    @Environment(\.appearance) private var appearance
    let label: Text

    public init(label: Text) {
        self.label = label
    }

    public var body: some View {
        label
            .designText(\.inkTertiary, size: Tokens.TextSize.small)
            .lineLimit(1)
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .padding(.bottom, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity, minHeight: CGFloat(Tokens.Spacing.step24), alignment: .bottomLeading)
    }
}

public struct OverviewTile: View {
    @Environment(\.appearance) private var appearance
    let entry: OverviewEntry
    let index: Int
    let size: OverviewSize
    let hot: Bool
    let dimmed: Bool
    let still: Bool
    let aim: (String?) -> Void
    @State private var entered = false

    public init(entry: OverviewEntry, index: Int, size: OverviewSize, hot: Bool, dimmed: Bool, still: Bool = false,
                aim: @escaping (String?) -> Void) {
        self.entry = entry
        self.index = index
        self.size = size
        self.hot = hot
        self.dimmed = dimmed
        self.still = still
        self.aim = aim
    }

    private var shown: Bool { entered || still }
    private var enterDelay: Double { Double(min(index, SheetValues.overviewStaggerCap)) * SheetValues.overviewTileStagger }
    private var lift: Double { still ? Tokens.Spacing.step2 : Tokens.Size.overviewHoverLift }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                Text(verbatim: entry.subject)
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(SheetValues.overviewTitleLines)
                    .lineHeight(Tokens.LineHeight.body * Tokens.TextSize.body, size: Tokens.TextSize.body)
                Text(verbatim: entry.preview)
                    .designText(\.inkSecondary, size: Tokens.TextSize.body)
                    .lineLimit(size.lines)
                    .lineHeight(SheetValues.overviewTileTextLine * Tokens.TextSize.body, size: Tokens.TextSize.body)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .help(Text(verbatim: entry.subject))
            .padding(.horizontal, CGFloat(Tokens.Size.edge))
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .padding(.bottom, CGFloat(Tokens.Spacing.step44))
            Spacer(minLength: 0)
        }
        .frame(height: CGFloat(size.tileHeight))
        .background(shape.fill(appearance.color(\.well)))
        .ring(shape, entry.current ? appearance.color(\.inkTertiary) : appearance.color(\.line))
        .overlay(alignment: .bottomLeading) { tag }
        .overlay(alignment: .bottomTrailing) { commands }
        .clipShape(shape)
        .contentShape(shape)
        .background {
            if hot, !still, let layer = Shadows.overviewHoverLight.first {
                shape.inset(by: CGFloat(-layer.spread))
                    .fill(appearance.paint(layer.color))
                    .blur(radius: CGFloat(layer.blur / 2))
                    .offset(x: CGFloat(layer.x), y: CGFloat(layer.y))
            }
        }
        .opacity(shown ? (dimmed && !still ? Tokens.Opacity.overviewOther : 1) : 0)
        .animation(appearance.ease(Tokens.Duration.tileHover, SheetValues.cssEase, delay: enterDelay), value: entered)
        .scaleEffect(shown && !still ? (hot ? Tokens.Scale.overviewHot : dimmed ? Tokens.Scale.overviewOther : 1) : 1)
        .offset(y: shown ? (hot ? -lift : 0) : Tokens.Size.overviewTileEnter)
        .animation(appearance.ease(Tokens.Duration.rowSequence, delay: enterDelay), value: entered)
        .onAppear { if !still { entered = true } }
        .onHover { inside in
            if inside { aim(entry.id) } else if hot { aim(nil) }
        }
        .animation(appearance.ease(still ? Tokens.Duration.rowSequence : Tokens.Duration.tileHover), value: hot)
        .animation(appearance.ease(Tokens.Duration.tileHover), value: dimmed)
        .onTapGesture { entry.choose() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { entry.choose() }
    }

    private var head: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Group {
                switch entry.mark {
                case .text(let text): Text(verbatim: text)
                case .icon(let icon): Glyph(icon)
                }
            }
            .typeStyle(Tokens.TextStyle.mark)
            .foregroundStyle(appearance.color(\.ink))
            .frame(width: CGFloat(Tokens.Size.symbolSize), height: CGFloat(Tokens.Size.symbolSize))
            .overlay(Circle().strokeBorder(appearance.color(\.ink).opacity(Tokens.Opacity.ringOnMark), lineWidth: CGFloat(Tokens.Size.hairline)))
            .overlay(alignment: .topTrailing) {
                if entry.unread {
                    Circle().fill(appearance.color(\.ink))
                        .frame(width: CGFloat(Tokens.Spacing.step8), height: CGFloat(Tokens.Spacing.step8))
                        .background(Circle().fill(appearance.color(\.well)).padding(-CGFloat(Tokens.Size.markSeparatorRing)))
                        .offset(x: CGFloat(Tokens.Spacing.step2), y: -CGFloat(Tokens.Spacing.step2))
                }
            }
            .padding(.trailing, CGFloat(Tokens.Spacing.step4))
            entry.title.designText(size: Tokens.TextSize.body, weight: .medium).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            entry.date.designText(\.inkTertiary, size: Tokens.TextSize.small).monospacedDigit().lineLimit(1).fixedSize()
            if let close = entry.close {
                CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: appearance.color(\.ink), pressed: false, action: close)
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Size.headerHeight))
    }

    @ViewBuilder
    private var tag: some View {
        if let tag = entry.tag {
            tag
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .padding(.horizontal, CGFloat(Tokens.Size.edge))
                .padding(.bottom, CGFloat(Tokens.Spacing.step12))
        }
    }

    @ViewBuilder
    private var commands: some View {
        if !entry.commands.isEmpty {
            HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                ForEach(entry.commands) { command in
                    SymbolButton(help: command.help, glyph: command.icon, tone: command.tone, hoverTone: command.tone, plate: \.lane,
                                 hover: .fill, action: command.run)
                }
            }
            .padding(CGFloat(Tokens.Spacing.step8))
            .opacity(hot ? 1 : 0)
            .animation(appearance.ease(Tokens.Duration.chevron, SheetValues.cssEase), value: hot)
            .offset(y: hot ? 0 : Tokens.Size.overviewActionsOffset)
            .animation(appearance.ease(Tokens.Duration.tileHover), value: hot)
            .allowsHitTesting(hot)
        }
    }
}
