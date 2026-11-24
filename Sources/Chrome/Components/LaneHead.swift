import AppKit
import Design
import Shell
import SwiftUI

public struct LaneHead<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let scrolled: Bool
    let markFirst: Bool
    let content: Content

    /// `markFirst`: the head opens with a mark, which then sits in the lane's corner, concentric with it.
    public init(scrolled: Bool = false, markFirst: Bool = false, @ViewBuilder content: () -> Content) {
        self.scrolled = scrolled
        self.markFirst = markFirst
        self.content = content()
    }

    /// The gap after a leading mark that keeps the title on the text edge.
    public static var markTitleGap: CGFloat { Raster.textEdge - Raster.cornerInset - Raster.mark }

    public var body: some View {
        HStack(spacing: Raster.gap) { content }
            .environment(\.headTool, true)
            .padding(.leading, markFirst ? Raster.cornerInset : Raster.markEdge)
            .padding(.trailing, CGFloat(Tokens.Size.headPadRight))
            .frame(height: Raster.head)
            .frame(maxWidth: .infinity)
            .background(appearance.color(\.lane))
            .overlay(alignment: .bottom) {
                Hairline().opacity(scrolled ? 1 : 0)
            }
            .animation(appearance.ease(scrolled ? Tokens.Duration.scrollLineIn : Tokens.Duration.scrollLineOut), value: scrolled)
    }
}

extension LaneHead {
    public init<Title: View, Actions: View>(scrolled: Bool = false, markFirst: Bool = false, search: HeadSearch? = nil, filter: HeadTool? = nil,
                                            view: HeadTool? = nil, fold: LaneFold? = nil, @ViewBuilder title: () -> Title,
                                            @ViewBuilder actions: () -> Actions) where Content == HeadSlots<Title, Actions> {
        self.init(scrolled: scrolled, markFirst: markFirst) {
            HeadSlots(search: search, filter: filter, view: view, fold: fold, title: title(), actions: actions())
        }
    }

    /// Head with a trailing part after the search, filter and view tools: values and commands that belong to what is shown.
    public init<Title: View, Actions: View, Trailing: View>(scrolled: Bool = false, search: HeadSearch? = nil, filter: HeadTool? = nil,
                                                            view: HeadTool? = nil, fold: LaneFold? = nil, @ViewBuilder title: () -> Title,
                                                            @ViewBuilder actions: () -> Actions,
                                                            @ViewBuilder trailing: () -> Trailing) where Content == HeadSlots<Title, Actions> {
        self.init(scrolled: scrolled) {
            HeadSlots(search: search, filter: filter, view: view, fold: fold, title: title(), actions: actions(), trailing: AnyView(trailing()))
        }
    }

    public init<Title: View>(scrolled: Bool = false, search: HeadSearch? = nil, filter: HeadTool? = nil,
                             view: HeadTool? = nil, fold: LaneFold? = nil,
                             @ViewBuilder title: () -> Title) where Content == HeadSlots<Title, EmptyView> {
        self.init(scrolled: scrolled, search: search, filter: filter, view: view, fold: fold, title: title) { EmptyView() }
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
    let trailing: AnyView?
    @State private var trailingWidth = 0.0
    @State private var room: Double?
    @State private var titleWidth: Double?
    @State private var actionsWidth = 0.0
    @State private var foldWidth = 0.0
    @State private var toolWidths: [HeadSlot: Double] = [:]
    @State private var moreAnchor = AnchorBox()

    init(search: HeadSearch?, filter: HeadTool?, view: HeadTool?, fold: LaneFold?, title: Title, actions: Actions, trailing: AnyView? = nil) {
        self.search = search
        self.filter = filter
        self.view = view
        self.fold = fold
        self.title = title
        self.actions = actions
        self.trailing = trailing
    }

    public var body: some View {
        let tools = self.tools
        let plan = plan(tools)
        let spilled = plan.overflow.compactMap { slot in tools.first { $0.slot == slot.action } }
        let lone = spilled.count == 1 && (toolWidths[spilled[0].slot] ?? Tokens.Size.symbolSize) <= Tokens.Size.symbolSize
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
                if let trailing {
                    trailing
                        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { trailingWidth = $0 }
                }
                if let fold {
                    LaneTools(fold: fold)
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
            result.append(HeadSlotTool(slot: .search, tool: HeadTool(help: appearance.string(search.active ? "chrome.search.close" : search.labelKey), glyph: .search,
                                                                     selected: search.active, action: search.toggle)))
        }
        if let filter { result.append(HeadSlotTool(slot: .filter, tool: filter)) }
        if let view { result.append(HeadSlotTool(slot: .view, tool: view)) }
        return result
    }

    private func plan(_ tools: [HeadSlotTool]) -> CommandPlan<HeadSlot> {
        let slots = tools.map { tool in
            CommandSlot(id: tool.slot.rawValue, action: tool.slot, priority: tool.slot.priority,
                        cost: toolWidths[tool.slot] ?? Tokens.Size.symbolSize)
        }
        let gap = Double(Raster.gap)
        let need = ((search?.active ?? false) ? nil : titleWidth) ?? Tokens.Size.headTitleMinWidth
        let width = room.map { $0 - need - actionsWidth - trailingWidth - (foldWidth > 0 ? foldWidth + gap : 0) - Double(HeadSlot.partGaps) * gap } ?? .infinity
        return CommandBarEngine.plan(main: slots, tail: [], fan: [], fold: [], staticMore: false, width: width)
    }

    private func more(_ hidden: [HeadSlotTool]) -> some View {
        return SymbolButton(help: appearance.string("chrome.lane.more"), glyph: .more) {
            moreAnchor.showMenu(hidden.map { tool in
                .row(MenuItem(id: "head." + tool.slot.rawValue, label: Text(verbatim: tool.tool.help), checked: tool.tool.selected,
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

    fileprivate static let partGaps = 3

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
