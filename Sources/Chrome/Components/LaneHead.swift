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
    let search: HeadSearch?
    let filter: HeadTool?
    let view: HeadTool?
    let fold: LaneFold?
    let title: Title
    let actions: Actions

    public var body: some View {
        if let search, search.active {
            LaneSearch(search: search)
        } else {
            title
        }
        HeadTools { actions }
        Spacer(minLength: 0)
        HeadTools {
            if let search {
                HeadToolButton(tool: HeadTool(help: search.active ? search.closeHelp : search.openHelp, glyph: .search, selected: search.active,
                                              action: search.toggle))
            }
            if let filter { HeadToolButton(tool: filter) }
            if let view { HeadToolButton(tool: view) }
            if let fold { LaneTools(desk: fold.desk, lane: fold.lane, name: fold.name, grows: fold.grows) }
        }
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
    let count: String?
    let help: Text?
    let menuTitle: Text?
    let menu: (() -> [MenuEntry])?
    @State private var hovering = false
    @State private var open = false
    @State private var anchor = AnchorBox()

    public init(text: Text, count: String? = nil, help: Text? = nil, menuTitle: Text? = nil, menu: (() -> [MenuEntry])? = nil) {
        self.text = text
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
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering || open)
    }

    private var label: some View {
        let lit = menu != nil && (hovering || open)
        return text
            .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, Raster.rowInset)
            .frame(height: Raster.mark)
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
