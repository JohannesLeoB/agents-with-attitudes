import Design
import Shell
import SwiftUI

public struct OverviewCommand: Identifiable {
    public let id: String
    public let help: String
    public let icon: Icon
    public let tone: KeyPath<Colors, ColorValue>
    public let run: () -> Void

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
    let mark: MarkFace
    let headline: Text
    let headlineTruncation: Text.TruncationMode
    let meta: Text?
    let highlighted: Bool
    let signal: Bool
    let body: String
    let preview: String
    let badge: Text?
    let current: Bool
    let close: (() -> Void)?
    let commands: [OverviewCommand]
    let choose: () -> Void

    public init(id: String, mark: MarkFace, headline: Text, headlineTruncation: Text.TruncationMode = .tail, meta: Text?, highlighted: Bool,
                signal: Bool = false, body: String, preview: String, badge: Text? = nil, current: Bool, close: (() -> Void)? = nil, commands: [OverviewCommand] = [],
                choose: @escaping () -> Void) {
        self.id = id
        self.mark = mark
        self.headline = headline
        self.headlineTruncation = headlineTruncation
        self.meta = meta
        self.highlighted = highlighted
        self.signal = signal
        self.body = body
        self.preview = preview
        self.badge = badge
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

public enum TileHover: Sendable {
    case pop
    case lift
}

public struct OverviewGrid: View {
    let groups: [OverviewGroup]
    let size: OverviewSize
    let hot: String?
    let entrance: Bool
    let hover: TileHover
    let aim: (String?) -> Void
    let more: (() -> Void)?

    public init(entries: [OverviewEntry], size: OverviewSize, hot: String?, entrance: Bool = true, hover: TileHover = .pop,
                aim: @escaping (String?) -> Void, more: (() -> Void)? = nil) {
        self.init(groups: [OverviewGroup(id: "", label: nil, entries: entries)], size: size, hot: hot, entrance: entrance, hover: hover,
                  aim: aim, more: more)
    }

    public init(groups: [OverviewGroup], size: OverviewSize, hot: String?, entrance: Bool = true, hover: TileHover = .pop,
                aim: @escaping (String?) -> Void, more: (() -> Void)? = nil) {
        self.groups = groups
        self.size = size
        self.hot = hot
        self.entrance = entrance
        self.hover = hover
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
                                         dimmed: hot != nil && hot != entry.id, entrance: entrance, hover: hover, aim: aim)
                        }
                    } header: {
                        if let label = group.label { SectionHead(text: label) }
                    }
                }
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.top, Raster.onFirstLine(Raster.head))
            .padding(.bottom, Raster.listInset)
        }
        .loadsAhead { more?() }
    }
}

public struct OverviewTile: View {
    @Environment(\.appearance) private var appearance
    let entry: OverviewEntry
    let index: Int
    let size: OverviewSize
    let hot: Bool
    let dimmed: Bool
    let entrance: Bool
    let hover: TileHover
    let aim: (String?) -> Void
    @State private var entered = false

    public init(entry: OverviewEntry, index: Int, size: OverviewSize, hot: Bool, dimmed: Bool, entrance: Bool = true, hover: TileHover = .pop,
                aim: @escaping (String?) -> Void) {
        self.entry = entry
        self.index = index
        self.size = size
        self.hot = hot
        self.dimmed = dimmed
        self.entrance = entrance
        self.hover = hover
        self.aim = aim
    }

    private var pops: Bool { hover == .pop }
    private var shown: Bool { entered || !entrance }
    private var enterDelay: Double { Double(min(index, SheetValues.overviewStaggerCap)) * SheetValues.overviewTileStagger }
    private var lift: Double { pops ? Tokens.Size.overviewHoverLift : Tokens.Spacing.step2 }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)) }

    private var fits: Bool { size.fitsContent }

    private var bottom: CGFloat {
        fits && entry.badge == nil && entry.commands.isEmpty ? CGFloat(Tokens.Size.edge) : Raster.head
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if fits { stackedHead } else { head }
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                Text(verbatim: entry.body)
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(SheetValues.overviewTitleLines, reservesSpace: fits)
                    .lineHeight(Tokens.LineHeight.body * Tokens.TextSize.body, size: Tokens.TextSize.body)
                    .fixedSize(horizontal: false, vertical: fits)
                if !entry.preview.isEmpty {
                    Text(verbatim: entry.preview)
                        .designText(\.inkSecondary, size: Tokens.TextSize.body)
                        .lineLimit(size.lines)
                        .lineHeight(SheetValues.overviewTileTextLine * Tokens.TextSize.body, size: Tokens.TextSize.body)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .help(Text(verbatim: entry.body))
            .padding(.horizontal, CGFloat(Tokens.Size.edge))
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .padding(.bottom, bottom)
            if !fits { Spacer(minLength: 0) }
        }
        .frame(height: fits ? nil : CGFloat(size.tileHeight))
        .background(shape.fill(appearance.color(\.well)))
        .ring(shape, entry.current ? appearance.color(\.inkTertiary) : appearance.color(\.line))
        .overlay(alignment: .bottomLeading) { badge }
        .overlay(alignment: .bottomTrailing) { commands }
        .clipShape(shape)
        .contentShape(shape)
        .background {
            if hot, pops, let layer = Shadows.overviewHoverLight.first {
                shape.inset(by: CGFloat(-layer.spread))
                    .fill(appearance.paint(layer.color))
                    .blur(radius: CGFloat(layer.blur / 2))
                    .offset(x: CGFloat(layer.x), y: CGFloat(layer.y))
            }
        }
        .opacity(shown ? (dimmed && pops ? Tokens.Opacity.overviewOther : 1) : 0)
        .animation(appearance.ease(Tokens.Duration.tileHover, SheetValues.cssEase, delay: enterDelay), value: entered)
        .scaleEffect(shown && pops ? (hot ? Tokens.Scale.overviewHot : dimmed ? Tokens.Scale.overviewOther : 1) : 1)
        .offset(y: shown ? (hot ? -lift : 0) : Tokens.Size.overviewTileEnter)
        .animation(appearance.ease(Tokens.Duration.rowSequence, delay: enterDelay), value: entered)
        .onAppear { if entrance { entered = true } }
        .onHover { inside in
            if inside { aim(entry.id) } else if hot { aim(nil) }
        }
        .animation(appearance.ease(pops ? Tokens.Duration.tileHover : Tokens.Duration.rowSequence), value: hot)
        .animation(appearance.ease(Tokens.Duration.tileHover), value: dimmed)
        .onTapGesture { entry.choose() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { entry.choose() }
    }

    private var dotTone: KeyPath<Colors, ColorValue> { entry.signal ? \.signal : \.ink }

    private var head: some View {
        let ink = appearance.color(\.ink)
        return CardHeader(front: false, ink: ink, inset: Raster.rowInset, dot: entry.highlighted ? AlertDot(tone: dotTone, backdrop: \.well) : nil) {
            MarkFaceView(face: entry.mark)
        } title: {
            entry.headline.designText(size: Tokens.TextSize.body, weight: .medium).lineLimit(1).truncationMode(entry.headlineTruncation)
                .frame(maxWidth: .infinity, alignment: .leading)
        } meta: {
            entry.meta?.designText(entry.signal ? \.signal : \.inkTertiary, size: Tokens.TextSize.small).monospacedDigit().lineLimit(1).fixedSize()
        } trailing: {
            if let close = entry.close {
                CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, pressed: false, action: close)
            }
        }
    }

    private var stackedHead: some View {
        let ink = appearance.color(\.ink)
        return HStack(spacing: Raster.gap) {
            Mark(ink: ink) { MarkFaceView(face: entry.mark) }
                .overlay(alignment: .topTrailing) { if entry.highlighted { AlertDot(tone: dotTone, backdrop: \.well) } }
                .padding(.trailing, Raster.markGap - Raster.gap)
            VStack(alignment: .leading, spacing: 0) {
                entry.headline
                    .designText(size: Tokens.TextSize.body, weight: .medium)
                    .lineLimit(SheetValues.overviewTitleLines)
                    .truncationMode(entry.headlineTruncation)
                    .fixedSize(horizontal: false, vertical: true)
                entry.meta?
                    .designText(entry.signal ? \.signal : \.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let close = entry.close {
                CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, pressed: false, action: close)
            }
        }
        .padding(.leading, Raster.rowInset)
        .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        .frame(minHeight: Raster.head)
    }

    @ViewBuilder
    private var badge: some View {
        if let badge = entry.badge {
            badge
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
