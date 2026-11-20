import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

public enum MenuAnchor {
    case rect(NSRect)
    case point(NSPoint)
}

@MainActor
public final class MenuPanel {
    public static let shared = MenuPanel()

    private var panel: NSPanel?
    private var closing: () -> Void = {}
    private var generation = 0

    @discardableResult
    public func show(entries: [MenuEntry], anchor: MenuAnchor, window: NSWindow?, appearance: Appearance, desk: DeskState? = nil,
                     onClose: @escaping () -> Void = {}) -> Int {
        generation += 1
        let ticket = generation
        close()
        closing = onClose
        guard let window = window ?? NSApp.keyWindow else { return ticket }
        let margin = CGFloat(ShadowLayer.reach(appearance.shadows.floating))
        let wrapped = entries.map { entry -> MenuEntry in
            guard case .row(let row) = entry else { return entry }
            return .row(MenuItem(id: row.id, label: row.label, meta: row.meta, checked: row.checked, danger: row.danger) { [weak self] in
                self?.close()
                row.action()
            })
        }
        let natural = NSHostingView(rootView: AnchoredMenu(entries: wrapped).environment(\.appearance, appearance)).fittingSize.width
        let width = MenuWidthEngine.width(fitting: Double(natural))
        let root = AnchoredMenu(width: width, entries: wrapped, dismiss: { [weak self] in self?.close() })
            .padding(margin)
            .environment(\.appearance, appearance)
        let host = NSHostingView(rootView: root)
        let size = host.fittingSize
        let menuHeight = size.height - 2 * margin
        let menuWidth = size.width - 2 * margin
        let bounds = window.frame
        let gap = CGFloat(Tokens.Spacing.step4)
        let edge = CGFloat(Tokens.Size.edge)
        let left: CGFloat
        var top: CGFloat
        switch anchor {
        case .rect(let rect):
            if let desk {
                left = bounds.minX + CGFloat(MenuAlignEngine.left(anchor: Double(rect.minX - bounds.minX), anchorWidth: Double(rect.width), width: Double(menuWidth),
                                                                  lanes: desk.widths, measure: desk.measure, windowWidth: Double(bounds.width)))
            } else {
                left = rect.minX
            }
            top = rect.minY - gap
            if top - menuHeight < bounds.minY + edge { top = rect.maxY + gap + menuHeight }
        case .point(let point):
            left = point.x
            top = point.y
            if top - menuHeight < bounds.minY + edge { top = max(bounds.minY + edge + menuHeight, point.y + menuHeight) }
        }
        let x = max(bounds.minX + edge, min(left, bounds.maxX - menuWidth - edge))
        let frame = NSRect(x: x - margin, y: top - menuHeight - margin, width: size.width, height: size.height)
        let made = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        made.isOpaque = false
        made.backgroundColor = .clear
        made.hasShadow = false
        made.level = window.level
        made.contentView = host
        window.addChildWindow(made, ordered: .above)
        made.orderFront(nil)
        panel = made
        return ticket
    }

    public func isCurrent(_ ticket: Int) -> Bool { ticket == generation && panel != nil }

    public func close() {
        if let panel {
            panel.contentView = nil
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
        }
        panel = nil
        let done = closing
        closing = {}
        done()
    }
}

public enum MenuEntry: Identifiable {
    case row(MenuItem)
    case head(id: String, label: Text)
    case separator(id: String)

    public var id: String {
        switch self {
        case .row(let row): row.id
        case .head(let id, _): id
        case .separator(let id): id
        }
    }
}

public struct MenuItem: Identifiable {
    public let id: String
    let label: Text
    let meta: Text?
    let checked: Bool
    let glyph: Icon?
    let danger: Bool
    let action: () -> Void

    public init(id: String, label: Text, meta: Text? = nil, checked: Bool = false, glyph: Icon? = nil, danger: Bool = false,
                action: @escaping () -> Void) {
        self.id = id
        self.label = label
        self.meta = meta
        self.checked = checked
        self.glyph = glyph
        self.danger = danger
        self.action = action
    }
}

public struct AnchoredMenu: View {
    @Environment(\.appearance) private var appearance
    let width: Double?
    let entries: [MenuEntry]
    let dismiss: () -> Void

    public init(width: Double? = nil, entries: [MenuEntry], dismiss: @escaping () -> Void = {}) {
        self.width = width
        self.entries = entries
        self.dismiss = dismiss
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu))
        VStack(spacing: 0) {
            ForEach(entries) { entry in
                switch entry {
                case .row(let row): MenuRow(row: row)
                case .head(_, let label): head(label)
                case .separator: separator
                }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step4))
        .frame(width: width.map { CGFloat($0) })
        .fixedSize(horizontal: width == nil, vertical: false)
        .background(shape.fill(appearance.color(\.menu)))
        .shadowLayers(shape)
        .eventMonitor([.leftMouseDown, .rightMouseDown, .keyDown]) { sample in
            if sample.event.type == .keyDown {
                guard sample.event.keyCode == UInt16(kVK_Escape) else { return false }
                dismiss()
                return true
            }
            if sample.local == nil { dismiss() }
            return false
        }
    }

    private func head(_ label: Text) -> some View {
        label
            .lineLimit(1)
            .font(.face(Tokens.TextSize.small))
            .foregroundStyle(appearance.color(\.inkTertiary))
            .padding(.horizontal, CGFloat(Tokens.Size.menuSeparatorInset))
            .padding(.bottom, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity, minHeight: CGFloat(Tokens.Size.chipHeight), alignment: .bottomLeading)
    }

    private var separator: some View {
        Rectangle()
            .fill(appearance.color(\.line))
            .frame(height: CGFloat(Tokens.Size.hairline))
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
            .padding(.horizontal, CGFloat(Tokens.Size.menuSeparatorInset))
    }
}

public struct MenuRow: View {
    @Environment(\.appearance) private var appearance
    let row: MenuItem
    let highlighted: Bool
    let inverted: Bool
    @State private var hovering = false

    public init(row: MenuItem, highlighted: Bool = false, inverted: Bool = false) {
        self.row = row
        self.highlighted = highlighted
        self.inverted = inverted
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        Button(action: row.action) {
            HStack(spacing: CGFloat(Tokens.Size.menuRowGap)) {
                Group {
                    if let glyph = row.glyph {
                        Glyph.small(glyph)
                            .foregroundStyle(appearance.color(ink.tertiary))
                    } else if row.checked {
                        Glyph.small(.check)
                            .foregroundStyle(appearance.color(ink.primary))
                    }
                }
                .frame(width: CGFloat(Tokens.Spacing.step12))
                row.label
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.label)
                    .font(.face(Tokens.TextSize.body))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let meta = row.meta {
                    meta
                        .font(.face(Tokens.TextSize.small))
                        .foregroundStyle(appearance.color(ink.tertiary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .foregroundStyle(appearance.color(row.danger ? \.signal : ink.primary))
            .padding(.horizontal, CGFloat(Tokens.Size.menuRowPadding))
            .frame(height: CGFloat(Tokens.Size.menuRowHeight))
            .background(
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
                    .fill(hovering || highlighted ? appearance.color(inverted ? \.inverseHot : \.hover) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

@MainActor
public final class AnchorBox {
    weak var view: NSView?
    weak var desk: DeskState?
    var appearance = Appearance(dark: false, still: false)

    public init() {}

    public func screenRect() -> NSRect? {
        guard let view, let window = view.window else { return nil }
        return window.convertToScreen(view.convert(view.bounds, to: nil))
    }

    @discardableResult
    public func showMenu(_ entries: [MenuEntry], onClose: @escaping () -> Void = {}) -> Int? {
        guard let rect = screenRect() else { return nil }
        return MenuPanel.shared.show(entries: entries, anchor: .rect(rect), window: view?.window ?? NSApp.keyWindow, appearance: appearance, desk: desk,
                                     onClose: onClose)
    }
}

public struct AnchorMarker: NSViewRepresentable {
    let box: AnchorBox
    @Environment(\.desk) private var desk
    @Environment(\.appearance) private var appearance

    public init(box: AnchorBox) {
        self.box = box
    }

    public func makeNSView(context: Context) -> NSView {
        let view = MarkerView()
        box.view = view
        box.desk = desk
        box.appearance = appearance
        return view
    }

    public func updateNSView(_ view: NSView, context: Context) {
        box.view = view
        box.desk = desk
        box.appearance = appearance
    }
}

private final class MarkerView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

public struct CommandHead<Action: Equatable & Sendable, Slot: View>: View {
    let strip: CommandStrip<Action, Slot>

    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil }, perform: @escaping (Action) -> Void,
                more: @escaping ([Action]) -> [MenuEntry], @ViewBuilder pill: @escaping () -> Slot) {
        strip = CommandStrip(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: { _ in nil }, shortcut: shortcut,
                             perform: { action, _ in perform(action) }, more: { actions, _ in more(actions) }, pill: pill, foot: false)
    }

    public var body: some View { strip }
}

public struct CommandFoot<Action: Equatable & Sendable, Slot: View>: View {
    let strip: CommandStrip<Action, Slot>

    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                label: @escaping (Action) -> Text? = { _ in nil }, shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil },
                perform: @escaping (Action, AnchorBox) -> Void, more: @escaping ([Action], AnchorBox) -> [MenuEntry],
                @ViewBuilder pill: @escaping () -> Slot) {
        strip = CommandStrip(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: label, shortcut: shortcut, perform: perform,
                             more: more, pill: pill, foot: true)
    }

    public var body: some View { strip }
}

extension CommandFoot where Slot == EmptyView {
    public init(plan: CommandPlan<Action>, moreHelp: String, glyph: @escaping (Action) -> Icon?, help: @escaping (Action) -> String,
                label: @escaping (Action) -> Text? = { _ in nil }, shortcut: @escaping (Action) -> KeyboardShortcut? = { _ in nil },
                perform: @escaping (Action, AnchorBox) -> Void, more: @escaping ([Action], AnchorBox) -> [MenuEntry]) {
        self.init(plan: plan, moreHelp: moreHelp, glyph: glyph, help: help, label: label, shortcut: shortcut, perform: perform, more: more) {
            EmptyView()
        }
    }
}

struct CommandStrip<Action: Equatable & Sendable, Slot: View>: View {
    @Environment(\.appearance) private var appearance
    let plan: CommandPlan<Action>
    let moreHelp: String
    let glyph: (Action) -> Icon?
    let help: (Action) -> String
    let label: (Action) -> Text?
    let shortcut: (Action) -> KeyboardShortcut?
    let perform: (Action, AnchorBox) -> Void
    let more: ([Action], AnchorBox) -> [MenuEntry]
    let pill: () -> Slot
    let foot: Bool

    var body: some View {
        HStack(spacing: Raster.gap) {
            group(plan.main)
            Spacer(minLength: 0)
            group(plan.end)
        }
        .environment(\.headTool, !foot)
        .padding(.leading, CGFloat(Tokens.Size.markEdge))
        .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
        .frame(height: Raster.head)
        .frame(maxWidth: .infinity)
        .background(appearance.color(\.lane))
        .overlay(alignment: .top) { if foot { Hairline() } }
    }

    private func group(_ slots: [CommandSlot<Action>]) -> some View {
        HStack(spacing: Raster.gap) {
            ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                view(slot)
            }
        }
    }

    @ViewBuilder
    private func view(_ slot: CommandSlot<Action>) -> some View {
        switch slot.kind {
        case .separator:
            Rectangle().fill(appearance.color(\.line)).frame(width: CGFloat(Tokens.Size.hairline), height: CGFloat(Tokens.Size.controlHeightSmall))
        case .pill:
            pill()
        case .more:
            Anchored { anchor in
                SymbolButton(help: moreHelp, glyph: .more, tone: \.inkSecondary, hover: .fill) {
                    anchor.showMenu(more(plan.overflow.compactMap(\.action), anchor))
                }
            }
        case .button:
            if let action = slot.action, let icon = glyph(action) {
                Anchored { anchor in
                    if let text = label(action), slot.cost > Tokens.Size.symbolSize {
                        TextButton(label: text, kind: .accent, disabled: slot.off) { perform(action, anchor) } glyph: { Glyph(icon) }
                            .keyboardShortcut(shortcut(action))
                    } else {
                        SymbolButton(help: help(action), glyph: icon, selected: slot.accent, disabled: slot.off,
                                     tone: slot.signal ? \.signal : \.inkSecondary, hoverTone: slot.signal ? \.signal : \.ink, hover: .fill) {
                            perform(action, anchor)
                        }
                        .keyboardShortcut(shortcut(action))
                    }
                }
            }
        }
    }
}

private struct Anchored<Content: View>: View {
    @State private var anchor = AnchorBox()
    @ViewBuilder let content: (AnchorBox) -> Content

    var body: some View {
        content(anchor).background(AnchorMarker(box: anchor))
    }
}
