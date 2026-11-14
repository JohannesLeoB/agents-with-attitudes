import Design
import Mail
import Shell
import SwiftUI

public struct LaneRow: View {
    @Environment(\.appearance) private var appearance
    let path: IconPath?
    let label: Text
    let selected: Bool
    let count: String?
    let countTone: KeyPath<Colors, ColorValue>
    let level: Int
    let action: () -> Void
    @State private var hovering = false

    public init(glyph: Icon, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, action: @escaping () -> Void) {
        self.init(path: glyph.path, label: label, selected: selected, count: count, countTone: countTone, action: action)
    }

    public init(path: IconPath?, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, level: Int = 0, action: @escaping () -> Void) {
        self.path = path
        self.label = label
        self.selected = selected
        self.count = count
        self.countTone = countTone
        self.level = level
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        Button(action: action) {
            HStack(spacing: CGFloat(Tokens.Spacing.step20)) {
                if level > 0 { Color.clear.frame(width: CGFloat(Tokens.Size.symbolSize) * CGFloat(level) * 0.6) }
                if let path {
                    Mark(inverted: selected, tone: selected ? \.onInverse : \.inkTertiary) { Glyph(path: path) }
                }
                label
                    .designText(selected ? \.onInverse : \.ink, size: Tokens.TextSize.body, weight: selected ? .medium : .regular)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let count {
                    Counter(value: count, tone: countTone)
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            .frame(height: CGFloat(Tokens.Size.rowHeight))
            .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
            .ring(shape, hovering && !selected ? appearance.color(\.lineStrong) : nil)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct LaneHead<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let scrolled: Bool
    let lane: LaneKind
    let content: Content

    public init(scrolled: Bool = false, lane: LaneKind = .leading, @ViewBuilder content: () -> Content) {
        self.scrolled = scrolled
        self.lane = lane
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: CGFloat(lane.headGap)) { content }
            .padding(.leading, CGFloat(lane.headLeading))
            .padding(.trailing, CGFloat(lane.headTrailing))
            .frame(height: CGFloat(Tokens.Size.headerHeight))
            .frame(maxWidth: .infinity)
            .background(appearance.color(\.lane))
            .overlay(alignment: .bottom) {
                Rectangle().fill(scrolled ? appearance.color(\.line) : Color.clear).frame(height: CGFloat(Tokens.Size.hairline))
            }
            .animation(appearance.ease(scrolled ? Tokens.Duration.scrollLineIn : Tokens.Duration.scrollLineOut), value: scrolled)
    }
}

public struct HeaderTitle: View {
    let text: Text

    public init(text: Text) {
        self.text = text
    }

    public var body: some View {
        text
            .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(text)
            .layoutPriority(1)
    }
}

public struct Hairline: View {
    @Environment(\.appearance) private var appearance
    let tone: KeyPath<Colors, ColorValue>

    public init(tone: KeyPath<Colors, ColorValue> = \.line) {
        self.tone = tone
    }

    public var body: some View {
        Rectangle().fill(appearance.color(tone)).frame(height: CGFloat(Tokens.Size.hairline))
    }
}

public struct MessageRow<Mark: View, Content: View>: View {
    let fill: Color
    let ring: Color?
    let separated: Bool
    let mark: Mark
    let content: Content

    public init(fill: Color, ring: Color?, separated: Bool, @ViewBuilder mark: () -> Mark, @ViewBuilder content: () -> Content) {
        self.fill = fill
        self.ring = ring
        self.separated = separated
        self.mark = mark()
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(alignment: .top, spacing: CGFloat(Tokens.Spacing.step20)) {
            mark
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.top, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step12))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .background(shape.fill(fill))
        .ring(shape, ring)
        .overlay(alignment: .bottom) {
            if separated {
                Hairline()
                    .padding(.leading, CGFloat(Tokens.Spacing.step56))
                    .padding(.trailing, CGFloat(Tokens.Spacing.step8))
            }
        }
    }
}

public enum MarkSize {
    case regular
    case small
}

public enum MarkFill {
    case rest
    case filled
    case signal
}

public struct Mark<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let size: MarkSize
    let fill: MarkFill
    let inverted: Bool
    let tone: KeyPath<Colors, ColorValue>?
    let content: Content

    public init(size: MarkSize = .regular, fill: MarkFill = .rest, inverted: Bool = false,
                tone: KeyPath<Colors, ColorValue>? = nil, @ViewBuilder content: () -> Content) {
        self.size = size
        self.fill = fill
        self.inverted = inverted
        self.tone = tone
        self.content = content()
    }

    private var ink: InkSet { .of(inverted) }

    private var background: Color {
        switch fill {
        case .rest: size == .small ? appearance.color(\.lane) : Color.clear
        case .filled: appearance.color(ink.primary)
        case .signal: appearance.color(\.signal)
        }
    }

    private var foreground: Color {
        switch fill {
        case .rest: appearance.color(tone ?? ink.secondary)
        case .filled: appearance.color(inverted ? \.ink : \.lane)
        case .signal: appearance.color(\.onSignal)
        }
    }

    public var body: some View {
        let side = CGFloat(size == .regular ? Tokens.Size.symbolSize : Tokens.Size.chipHeight)
        content
            .typeStyle(Tokens.TextStyle.mark)
            .lineLimit(1)
            .foregroundStyle(foreground)
            .frame(width: side, height: side)
            .background(Circle().fill(background))
            .ring(Circle(), fill == .rest ? appearance.color(ink.line) : nil)
    }
}

public struct Counter: View {
    @Environment(\.appearance) private var appearance
    let value: String
    let tone: KeyPath<Colors, ColorValue>
    let ringTone: KeyPath<Colors, ColorValue>?

    public init(value: String, tone: KeyPath<Colors, ColorValue> = \.inkTertiary, ringTone: KeyPath<Colors, ColorValue>? = nil) {
        self.value = value
        self.tone = tone
        self.ringTone = ringTone
    }

    public var body: some View {
        let ringed = ringTone != nil
        let side = CGFloat(ringed ? Tokens.Size.chipHeight : Tokens.Spacing.step20)
        Text(verbatim: value)
            .typeStyle(Tokens.TextStyle.caption)
            .lineHeight(Tokens.LineHeight.counter * Tokens.TextStyle.caption.size, size: Tokens.TextStyle.caption.size)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(appearance.color(tone))
            .padding(.horizontal, CGFloat(ringed ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
            .frame(minWidth: side, minHeight: side, maxHeight: side)
            .ring(Pill(), ringTone.map { appearance.color($0) })
    }
}

public struct StripMarkItem: Identifiable {
    public let id: String
    let face: StripFace
    let help: Text
    let selected: Bool
    let dot: Bool
    let accent: Bool
    let action: () -> Void

    public init(id: String, face: StripFace, help: Text, selected: Bool, dot: Bool, accent: Bool = false, action: @escaping () -> Void) {
        self.id = id
        self.face = face
        self.help = help
        self.selected = selected
        self.dot = dot
        self.accent = accent
        self.action = action
    }
}

public struct StripMarks: View {
    let items: [StripMarkItem]

    public init(items: [StripMarkItem]) {
        self.items = items
    }

    public var body: some View {
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            ForEach(items.filter { !$0.accent }) { item in
                StripMarkView(item: item)
            }
            Spacer(minLength: 0)
            ForEach(items.filter(\.accent)) { item in
                StripMarkView(item: item)
            }
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

public struct StripMarkView: View {
    @Environment(\.appearance) private var appearance
    let item: StripMarkItem

    public init(item: StripMarkItem) {
        self.item = item
    }

    public var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        let line = CGFloat(Tokens.Size.hairline)
        Button(action: item.action) {
            Group {
                switch item.face {
                case .glyph(let icon): Glyph(icon)
                case .text(let value): Text(verbatim: value).lineLimit(1)
                }
            }
            .designText(item.accent || item.selected ? \.lane : \.inkSecondary, size: Tokens.TextSize.small, weight: .medium)
            .frame(width: side, height: side)
            .background(Circle().fill(item.accent || item.selected ? appearance.color(\.ink) : Color.clear))
            .overlay(Circle().strokeBorder(item.accent || item.selected ? Color.clear : appearance.color(\.lineStrong), lineWidth: line))
            .overlay(alignment: .topTrailing) {
                if item.dot {
                    Circle().fill(appearance.color(\.ink))
                        .frame(width: CGFloat(Tokens.Spacing.statusDot), height: CGFloat(Tokens.Spacing.statusDot))
                        .background(Circle().fill(appearance.color(\.lane)).padding(-CGFloat(Tokens.Size.markSeparatorRing)))
                        .offset(x: line, y: -line)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(item.help)
        .accessibilityLabel(item.help)
    }
}

extension View {
    public func loadsAhead(spacer: Double = 0, perform: @escaping () -> Void) -> some View {
        onScrollGeometryChange(for: Bool.self) { geometry in
            ListWindowEngine.remaining(content: Double(geometry.contentSize.height), offset: Double(geometry.contentOffset.y),
                                       container: Double(geometry.containerSize.height), spacer: spacer) < SheetValues.listLoadAhead
        } action: { was, near in
            if !was, near { perform() }
        }
    }
}
