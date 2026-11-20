import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct LaneRow<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let path: IconPath?
    let letters: String?
    let ink: Color?
    let label: Text
    let selected: Bool
    let count: String?
    let countTone: KeyPath<Colors, ColorValue>
    let level: Int
    let menu: (() -> [MenuEntry])?
    let action: () -> Void
    let trailing: Trailing
    @State private var hovering = false
    @State private var menuOpen = false

    public init(path: IconPath?, letters: String? = nil, ink: Color? = nil, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, level: Int = 0, menu: (() -> [MenuEntry])? = nil,
                action: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.path = path
        self.letters = letters
        self.ink = ink
        self.label = label
        self.selected = selected
        self.count = count
        self.countTone = countTone
        self.level = level
        self.menu = menu
        self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(spacing: Raster.markGap) {
            if let path {
                Mark(inverted: selected, tone: selected ? \.onInverse : \.inkTertiary, ink: selected ? nil : ink) { Glyph(path: path) }
            } else if let letters {
                Mark(.text(letters), inverted: selected, tone: selected ? \.onInverse : \.inkTertiary, ink: selected ? nil : ink)
            }
            label
                .designText(selected ? \.onInverse : \.ink, size: Tokens.TextSize.body, weight: selected ? .medium : .regular)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(label)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Raster.gap) {
                if let count {
                    Counter(value: count, tone: countTone)
                }
                trailing
            }
        }
        .padding(.leading, Raster.rowInset + Raster.indent(level))
        .padding(.trailing, Raster.rowInset)
        .frame(height: Raster.row)
        .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
        .ring(shape, (hovering || menuOpen) && !selected ? appearance.color(\.lineStrong) : nil)
        .contentShape(shape)
        .onTapGesture(perform: action)
        .overlay {
            if let menu {
                RightClickOverlay { point in
                    menuOpen = true
                    MenuPanel.shared.show(entries: menu(), anchor: .point(point), window: NSApp.keyWindow, appearance: appearance) { menuOpen = false }
                }
            }
        }
        .environment(\.rowSelected, selected)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { action() }
    }
}

extension LaneRow where Trailing == EmptyView {
    public init(glyph: Icon, ink: Color? = nil, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: glyph.path, ink: ink, label: label, selected: selected, count: count, countTone: countTone, menu: menu,
                  action: action) { EmptyView() }
    }

    public init(letters: String, label: Text, selected: Bool, count: String? = nil, countTone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: nil, letters: letters, label: label, selected: selected, count: count, countTone: countTone, menu: menu,
                  action: action) { EmptyView() }
    }

    public init(path: IconPath?, label: Text, selected: Bool, count: String? = nil, countTone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                level: Int = 0, menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: path, label: label, selected: selected, count: count, countTone: countTone, level: level, menu: menu,
                  action: action) { EmptyView() }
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

public struct RichRow<Face: View, Title: View, Meta: View, Lines: View, Actions: View>: View {
    @Environment(\.appearance) private var appearance
    let selected: Bool
    let marked: Bool
    let menuOpen: Bool
    let separated: Bool
    let face: Face
    let title: Title
    let meta: Meta
    let lines: Lines
    let actions: Actions
    @State private var hovering = false

    public init(selected: Bool, marked: Bool = false, menuOpen: Bool = false, separated: Bool = false, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder lines: () -> Lines,
                @ViewBuilder actions: () -> Actions) {
        self.selected = selected
        self.marked = marked
        self.menuOpen = menuOpen
        self.separated = separated
        face = mark()
        self.title = title()
        self.meta = meta()
        self.lines = lines()
        self.actions = actions()
    }

    private var ring: Color? {
        if marked { return appearance.color(\.ink) }
        if (hovering || menuOpen) && !selected { return appearance.color(\.lineStrong) }
        return nil
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(alignment: .top, spacing: Raster.markGap) {
            face.frame(minHeight: Raster.row)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Raster.gap) {
                    title
                    Spacer(minLength: 0)
                    meta.opacity(hovering ? 0 : 1)
                }
                .frame(height: Raster.line)
                lines
            }
            .padding(.top, Raster.lineTop)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Raster.rowInset)
        .padding(.bottom, Raster.lineTop)
        .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
        .ring(shape, ring)
        .overlay(alignment: .bottom) {
            if separated {
                Hairline()
                    .padding(.leading, Raster.textEdge - Raster.listInset)
                    .padding(.trailing, Raster.rowInset)
            }
        }
        .overlay(alignment: .topTrailing) {
            if hovering {
                actions
                    .frame(height: Raster.row)
                    .padding(.trailing, Raster.rowInset)
            }
        }
        .environment(\.rowSelected, selected)
        .contentShape(shape)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}

extension RichRow where Actions == EmptyView {
    public init(selected: Bool, marked: Bool = false, menuOpen: Bool = false, separated: Bool = false, @ViewBuilder mark: () -> Face,
                @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta, @ViewBuilder lines: () -> Lines) {
        self.init(selected: selected, marked: marked, menuOpen: menuOpen, separated: separated, mark: mark, title: title, meta: meta,
                  lines: lines) { EmptyView() }
    }
}

public struct RowActions<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.rowSelected) private var selected
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) { content }
            .padding(.leading, Raster.rowInset)
            .background(appearance.color(selected ? \.inverse : \.lane))
    }
}

public struct RowAction: View {
    @Environment(\.rowSelected) private var selected
    let help: String
    let glyph: Icon
    let action: () -> Void

    public init(help: String, glyph: Icon, action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.action = action
    }

    public var body: some View {
        SymbolButton(help: help, glyph: glyph, tone: InkSet.of(selected).secondary, hoverTone: selected ? \.onInverse : \.ink,
                     plate: selected ? \.inverse : \.lane, ringTone: selected ? \.onInverseLine : \.lineStrong, hover: .tint, action: action)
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
        let side = CGFloat(ringed ? Tokens.Size.chipHeight : Tokens.Size.controlHeightSmall)
        Text(verbatim: value)
            .typeStyle(Tokens.TextStyle.caption)
            .lineHeight(Tokens.LineHeight.counter * Tokens.TextStyle.caption.size, size: Tokens.TextStyle.caption.size)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(appearance.color(tone))
            .padding(.horizontal, CGFloat(ringed ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
            .frame(minWidth: side, minHeight: side, maxHeight: side)
            .ring(Capsule(), ringTone.map { appearance.color($0) })
    }
}

extension View {
    public func loadsAhead(spacer: Double = 0, perform: @escaping () -> Void) -> some View {
        onScrollGeometryChange(for: Bool.self) { geometry in
            ListWindowEngine.remaining(content: Double(geometry.contentSize.height), offset: Double(geometry.contentOffset.y),
                                       container: Double(geometry.containerSize.height), spacer: spacer) < Tokens.Size.listLoadAhead
        } action: { was, near in
            if !was, near { perform() }
        }
    }
}
