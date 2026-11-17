import AppKit
import Design
import Shell
import SwiftUI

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
            .environment(\.headTool, true)
            .padding(.leading, CGFloat(lane.headLeading))
            .padding(.trailing, CGFloat(lane.headTrailing))
            .frame(height: Raster.head)
            .frame(maxWidth: .infinity)
            .background(appearance.color(\.lane))
            .overlay(alignment: .bottom) {
                Rectangle().fill(scrolled ? appearance.color(\.line) : Color.clear).frame(height: CGFloat(Tokens.Size.hairline))
            }
            .animation(appearance.ease(scrolled ? Tokens.Duration.scrollLineIn : Tokens.Duration.scrollLineOut), value: scrolled)
    }
}

extension LaneHead {
    public init<Title: View, Actions: View>(scrolled: Bool = false, lane: LaneKind, search: HeadSearch? = nil, filter: HeadTool? = nil,
                                            view: HeadTool? = nil, fold: LaneFold? = nil, @ViewBuilder title: () -> Title,
                                            @ViewBuilder actions: () -> Actions) where Content == HeadSlots<Title, Actions> {
        self.init(scrolled: scrolled, lane: lane) {
            HeadSlots(search: search, filter: filter, view: view, fold: fold, title: title(), actions: actions())
        }
    }

    public init<Title: View>(scrolled: Bool = false, lane: LaneKind, search: HeadSearch? = nil, filter: HeadTool? = nil,
                             view: HeadTool? = nil, fold: LaneFold? = nil,
                             @ViewBuilder title: () -> Title) where Content == HeadSlots<Title, EmptyView> {
        self.init(scrolled: scrolled, lane: lane, search: search, filter: filter, view: view, fold: fold, title: title) { EmptyView() }
    }
}

public struct HeadSlots<Title: View, Actions: View>: View {
    @Environment(\.appearance) private var appearance
    let search: HeadSearch?
    let filter: HeadTool?
    let view: HeadTool?
    let fold: LaneFold?
    let title: Title
    let actions: Actions
    @State private var room: Double?
    @State private var titleWidth: Double?
    @State private var actionsWidth = 0.0
    @State private var foldWidth = 0.0
    @State private var toolWidths: [HeadSlot: Double] = [:]
    @State private var moreAnchor = AnchorBox()

    init(search: HeadSearch?, filter: HeadTool?, view: HeadTool?, fold: LaneFold?, title: Title, actions: Actions) {
        self.search = search
        self.filter = filter
        self.view = view
        self.fold = fold
        self.title = title
        self.actions = actions
    }

    public var body: some View {
        let tools = self.tools
        let plan = plan(tools)
        let spilled = plan.overflow.compactMap { slot in tools.first { $0.slot == slot.action } }
        let lone = spilled.count == 1 && (toolWidths[spilled[0].slot] ?? ShellValues.commandIconCost) <= ShellValues.commandIconCost
        let shown = plan.main.compactMap { slot in tools.first { $0.slot == slot.action } } + (lone ? spilled : [])
        let hidden = lone ? [] : spilled
        HStack(spacing: Raster.gap) {
            if let search, search.active {
                LaneSearch(search: search)
            } else {
                title
            }
            HeadTools { actions }
                .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { actionsWidth = $0 }
            Spacer(minLength: 0)
            HeadTools {
                ForEach(shown, id: \.slot) { tool in
                    HeadToolButton(tool: tool.tool)
                        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { toolWidths[tool.slot] = $0 }
                }
                if !hidden.isEmpty { more(hidden) }
                if let fold {
                    LaneTools(desk: fold.desk, lane: fold.lane, name: fold.name, grows: fold.grows)
                        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { foldWidth = $0 }
                }
            }
        }
        .onPreferenceChange(HeadTitleWidth.self) { [titleWidth = $titleWidth] value in titleWidth.wrappedValue = value }
        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { room = $0 }
    }

    private var tools: [HeadSlotTool] {
        var result: [HeadSlotTool] = []
        if let search {
            result.append(HeadSlotTool(slot: .search, tool: HeadTool(help: search.active ? search.closeHelp : search.openHelp, glyph: .search,
                                                                     selected: search.active, action: search.toggle)))
        }
        if let filter { result.append(HeadSlotTool(slot: .filter, tool: filter)) }
        if let view { result.append(HeadSlotTool(slot: .view, tool: view)) }
        return result
    }

    private func plan(_ tools: [HeadSlotTool]) -> CommandPlan<HeadSlot> {
        let slots = tools.map { tool in
            CommandSlot(id: tool.slot.rawValue, action: tool.slot, priority: tool.slot.priority,
                        cost: toolWidths[tool.slot] ?? ShellValues.commandIconCost)
        }
        let gap = Tokens.Size.headGap
        let need = ((search?.active ?? false) ? nil : titleWidth) ?? Tokens.Size.headTitleMinWidth
        let width = room.map { $0 - need - actionsWidth - (foldWidth > 0 ? foldWidth + gap : 0) - 3 * gap } ?? .infinity
        return CommandBarEngine.plan(main: slots, tail: [], fan: [], fold: [], staticMore: false, width: width)
    }

    private func more(_ hidden: [HeadSlotTool]) -> some View {
        let check = appearance.text("lane.check")
        return SymbolButton(help: appearance.string("lane.more"), glyph: .more) {
            moreAnchor.showMenu(hidden.map { tool in
                .row(MenuItem(id: "head." + tool.slot.rawValue, label: Text(verbatim: tool.tool.help), check: tool.tool.selected ? check : nil,
                              action: tool.tool.action))
            })
        }
        .background {
            AnchorMarker(box: moreAnchor)
            ForEach(hidden.filter { $0.tool.anchor != nil }, id: \.slot) { tool in
                if let anchor = tool.tool.anchor { AnchorMarker(box: anchor) }
            }
        }
    }
}

enum HeadSlot: String, Equatable, Sendable {
    case search
    case filter
    case view

    var priority: Int {
        switch self {
        case .search: 0
        case .filter: 1
        case .view: 2
        }
    }
}

struct HeadSlotTool {
    let slot: HeadSlot
    let tool: HeadTool
}

struct HeadTitleWidth: PreferenceKey {
    static let defaultValue: Double? = nil

    static func reduce(value: inout Double?, nextValue: () -> Double?) {
        value = nextValue() ?? value
    }
}

public struct HeadTools<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: Raster.gap) { content }
            .environment(\.headTool, true)
    }
}

public struct HeadTool {
    let help: String
    let glyph: Icon
    let selected: Bool
    let label: Text?
    let tone: KeyPath<Colors, ColorValue>
    let anchor: AnchorBox?
    let action: () -> Void

    public init(help: String, glyph: Icon, selected: Bool = false, label: Text? = nil, tone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                anchor: AnchorBox? = nil, action: @escaping () -> Void) {
        self.help = help
        self.glyph = glyph
        self.selected = selected
        self.label = label
        self.tone = tone
        self.anchor = anchor
        self.action = action
    }
}

public struct HeadToolButton: View {
    let tool: HeadTool

    public init(tool: HeadTool) {
        self.tool = tool
    }

    public var body: some View {
        Group {
            if tool.selected, let label = tool.label {
                TextButton(label: label, kind: .accent, pressed: false, action: tool.action) { Glyph(tool.glyph) }
            } else {
                SymbolButton(help: tool.help, glyph: tool.glyph, selected: tool.selected, tone: tool.tone, action: tool.action)
            }
        }
        .help(Text(verbatim: tool.help))
        .background {
            if let anchor = tool.anchor { AnchorMarker(box: anchor) }
        }
    }
}

public struct LaneFold {
    let desk: DeskState
    let lane: LaneKind
    let name: String
    let grows: Bool

    public init(desk: DeskState, lane: LaneKind, name: String, grows: Bool = true) {
        self.desk = desk
        self.lane = lane
        self.name = name
        self.grows = grows
    }
}

public struct SearchScope {
    let label: Text
    let help: Text
    let action: () -> Void

    public init(label: Text, help: Text, action: @escaping () -> Void) {
        self.label = label
        self.help = help
        self.action = action
    }
}

public struct HeadSearch {
    let query: Binding<String>
    let active: Bool
    let placeholder: Text
    let labelKey: String
    let openHelp: String
    let closeHelp: String
    let scope: SearchScope?
    let toggle: () -> Void
    let submit: () -> Void

    public init(query: Binding<String>, active: Bool, placeholder: Text, labelKey: String, openHelp: String, closeHelp: String,
                scope: SearchScope? = nil, toggle: @escaping () -> Void, submit: @escaping () -> Void) {
        self.query = query
        self.active = active
        self.placeholder = placeholder
        self.labelKey = labelKey
        self.openHelp = openHelp
        self.closeHelp = closeHelp
        self.scope = scope
        self.toggle = toggle
        self.submit = submit
    }
}

public struct LaneSearch: View {
    let search: HeadSearch
    @FocusState private var focused: Bool

    public init(search: HeadSearch) {
        self.search = search
    }

    public var body: some View {
        InputField(text: search.query, placeholder: search.placeholder, labelKey: search.labelKey, focus: $focused) {
            if let scope = search.scope {
                TextButton(label: scope.label, kind: .quiet, size: .compact, truncates: true, action: scope.action)
                    .help(scope.help)
            }
        }
        .onSubmit(search.submit)
        .onKeyPress(.escape) {
            search.toggle()
            return .handled
        }
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.searchFocusDelay))
            focused = true
        }
    }
}

public struct HeaderTitle: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let detail: Text?
    let detailTone: KeyPath<Colors, ColorValue>
    let count: String?
    let help: Text?
    let menuTitle: Text?
    let menu: (() -> [MenuEntry])?
    @State private var hovering = false
    @State private var open = false
    @State private var anchor = AnchorBox()
    @State private var natural: Double?

    public init(text: Text, detail: Text? = nil, detailTone: KeyPath<Colors, ColorValue> = \.inkTertiary, count: String? = nil, help: Text? = nil,
                menuTitle: Text? = nil, menu: (() -> [MenuEntry])? = nil) {
        self.text = text
        self.detail = detail
        self.detailTone = detailTone
        self.count = count
        self.help = help
        self.menuTitle = menuTitle
        self.menu = menu
    }

    public var body: some View {
        HStack(spacing: Raster.gap) {
            if menu != nil {
                Button(action: show) { label }
                    .buttonStyle(.plain)
                    .overlay {
                        RightClickOverlay { _ in show() }
                    }
                    .onHover { hovering = $0 }
                    .accessibilityAction(named: menuTitle ?? text) { show() }
            } else {
                label
            }
            if let count { Counter(value: count) }
        }
        .help(help ?? text)
        .layoutPriority(1)
        .background(alignment: .leading) { probe }
        .preference(key: HeadTitleWidth.self, value: natural)
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering || open)
    }

    private var probe: some View {
        HStack(spacing: Raster.gap) {
            VStack(alignment: .leading, spacing: 0) {
                text.designText(\.ink, size: Tokens.TextSize.body, weight: .medium).lineLimit(1)
                if let detail { detail.designText(detailTone, size: Tokens.TextSize.small).lineLimit(1) }
            }
            if let count { Counter(value: count) }
        }
        .fixedSize()
        .hidden()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { natural = $0 }
    }

    private var label: some View {
        let lit = menu != nil && (hovering || open)
        return VStack(alignment: .leading, spacing: 0) {
            text
                .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.middle)
            if let detail {
                detail
                    .designText(detailTone, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
            .padding(.horizontal, Raster.rowInset)
            .frame(minHeight: Raster.mark)
            .background(Capsule().fill(lit ? appearance.color(\.hover) : Color.clear))
            .contentShape(Capsule())
            .padding(.horizontal, -Raster.rowInset)
            .background(AnchorMarker(box: anchor))
    }

    private func show() {
        guard let menu else { return }
        open = true
        anchor.showMenu(menu()) { open = false }
    }
}
