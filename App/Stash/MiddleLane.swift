import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct MiddleLane: View {
    let allItems: [Item]
    let filter: SidebarFilter
    let relations: [Relation]

    @Environment(AppState.self) private var app
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var scrolled = false
    @State private var searching = false
    @State private var sortAnchor = AnchorBox()
    @State private var viewAnchor = AnchorBox()

    private var visible: [Item] {
        let shown = SearchEngine.visibleItems(allItems, filter: filter, query: app.search, sort: app.sortOption)
        guard app.pickedShown, !app.picked.isEmpty else { return shown }
        return shown.filter { app.picked.contains($0.position) }
    }

    var body: some View {
        let shown = visible
        VStack(spacing: 0) {
            head(count: shown.count)
            Group {
                if shown.isEmpty {
                    ContentPlaceholder(kind: .noResults, title: appearance.text("stash.empty.title"), text: appearance.text("stash.empty.text"),
                                       glyph: { Glyph(.search) }, action: { EmptyView() })
                } else {
                    switch app.viewMode {
                    case .table: ItemTableView(items: shown)
                    case .tiles: ItemTilesView(items: shown, allItems: allItems)
                    case .stacks: ItemStacksView(items: shown)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .readsScrollEdge($scrolled)
        .onChange(of: filter) { closeSearch() }
    }

    private func head(count: Int) -> some View {
        LaneHead(scrolled: scrolled, lane: .center, search: search, filter: sortTool, view: viewTool,
                 fold: StashFold.lane(desk, .center, filter.title)) {
            HeaderTitle(text: Text(verbatim: filter.title), count: Format.number(count))
        } actions: {
            if !app.picked.isEmpty { pickTools }
        }
    }

    private var search: HeadSearch {
        @Bindable var app = app
        return HeadSearch(query: $app.search, active: searching || !app.search.isEmpty,
                          placeholder: appearance.text("stash.search.placeholder"), labelKey: "stash.search.label",
                          openHelp: appearance.string("stash.search.open"), closeHelp: appearance.string("stash.search.close"),
                          toggle: { searching || !app.search.isEmpty ? closeSearch() : (searching = true) }, submit: {})
    }

    private func closeSearch() {
        searching = false
        app.search = ""
    }

    private var sortTool: HeadTool? {
        guard app.viewMode != .table else { return nil }
        let help = appearance.format("stash.sort.named", app.sortOption.title)
        return HeadTool(help: help, glyph: .filter, selected: app.sortOption != .position, anchor: sortAnchor) {
            sortAnchor.showMenu(sortEntries)
        }
    }

    private var sortEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.head(id: "sort.head", label: appearance.text("stash.sort"))]
        entries += SortOption.allCases.map { option in
            .row(MenuItem(id: "sort." + option.rawValue, label: Text(verbatim: option.title),
                          check: app.sortOption == option ? appearance.text("stash.menu.check") : nil) { app.sortOption = option })
        }
        if app.viewMode == .stacks {
            entries.append(.separator(id: "group.separator"))
            entries.append(.head(id: "group.head", label: appearance.text("stash.group")))
            entries += GroupBy.allCases.map { option in
                .row(MenuItem(id: "group." + option.rawValue, label: Text(verbatim: option.title),
                              check: app.groupBy == option ? appearance.text("stash.menu.check") : nil) { app.groupBy = option })
            }
        }
        return entries
    }

    private var viewTool: HeadTool {
        HeadTool(help: appearance.format("stash.view.named", app.viewMode.title), glyph: app.viewMode.glyph, anchor: viewAnchor) {
            viewAnchor.showMenu(ViewMode.allCases.map { mode in
                .row(MenuItem(id: "view." + mode.rawValue, label: Text(verbatim: mode.title),
                              check: app.viewMode == mode ? appearance.text("stash.menu.check") : nil) { app.viewMode = mode })
            })
        }
    }

    @ViewBuilder
    private var pickTools: some View {
        SymbolButton(help: appearance.string(app.pickedShown ? "stash.picked.all" : "stash.picked.only"), glyph: .check,
                     selected: app.pickedShown) { app.pickedShown.toggle() }
        SymbolButton(help: appearance.string("stash.picked.clear"), glyph: .close) { app.picked = [] }
    }
}
