import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct MiddleLane: View {
    let allItems: [Item]
    let filter: SidebarFilter
    let relations: [Relation]

    @Environment(StashState.self) private var app
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(\.modelContext) private var context
    @Environment(\.session) private var session
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]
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
                if allItems.isEmpty {
                    ContentPlaceholder(kind: .empty, title: appearance.text("stash.empty.title"), text: appearance.text("stash.empty.text"),
                                       glyph: { Glyph(.box) })
                } else if shown.isEmpty {
                    ContentPlaceholder(kind: .noResults, title: appearance.text("stash.noMatch.title"), text: appearance.text("stash.noMatch.text"),
                                       glyph: { Glyph(.search) })
                } else {
                    switch app.viewMode {
                    case .table: ItemList(items: shown)
                    case .tiles: ItemTilesView(items: shown, allItems: allItems)
                    case .stacks: ItemStacksView(items: shown)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) { if !app.picked.isEmpty { bar } }
            .itemKeys(shown)
        }
        .readsScrollEdge($scrolled)
        .onChange(of: filter) { closeSearch() }
    }

    private func head(count: Int) -> some View {
        LaneHead(scrolled: scrolled, search: search, filter: sortTool, view: viewTool,
                 fold: desk.map { LaneFold(desk: $0, lane: .center, name: filter.title(appearance)) }) {
            HeaderTitle(text: Text(verbatim: filter.title(appearance)), count: Format.number(count), menuTitle: appearance.text("stash.export.head"),
                        menu: { export.entries(view: visible, title: filter.title(appearance), all: allItems) })
        } actions: {
            if !app.picked.isEmpty { pickTools }
        }
    }

    private var search: HeadSearch {
        @Bindable var app = app
        return HeadSearch(query: $app.search, active: searching || !app.search.isEmpty,
                          placeholder: appearance.text("stash.search.placeholder"), labelKey: "stash.search.label",
                          toggle: { searching || !app.search.isEmpty ? closeSearch() : (searching = true) }, submit: {})
    }

    private func closeSearch() {
        searching = false
        app.search = ""
    }

    private var sortTool: HeadTool {
        let help = appearance.format("stash.sort.named", appearance.string(app.sortOption.key))
        return HeadTool(help: help, glyph: .filter, selected: app.sortOption != .position, anchor: sortAnchor) {
            sortAnchor.showMenu(sortEntries)
        }
    }

    private var sortEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.head(id: "sort.head", label: appearance.text("stash.sort"))]
        entries += SortOption.allCases.map { option in
            .row(MenuItem(id: "sort." + option.rawValue, label: appearance.text(option.key),
                          checked: app.sortOption == option) { app.sortOption = option })
        }
        if app.viewMode == .stacks {
            entries.append(.separator(id: "group.separator"))
            entries.append(.head(id: "group.head", label: appearance.text("stash.group")))
            entries += GroupBy.allCases.map { option in
                .row(MenuItem(id: "group." + option.rawValue, label: appearance.text(option.key),
                              checked: app.groupBy == option) { app.groupBy = option })
            }
        }
        return entries
    }

    private var viewTool: HeadTool {
        HeadTool(help: appearance.format("stash.view.named", appearance.string(app.viewMode.key)), glyph: app.viewMode.glyph, anchor: viewAnchor) {
            viewAnchor.showMenu(ViewMode.allCases.map { mode in
                .row(MenuItem(id: "view." + mode.rawValue, label: appearance.text(mode.key),
                              checked: app.viewMode == mode) { app.viewMode = mode })
            })
        }
    }

    private var pickTools: some View {
        SymbolButton(help: appearance.string(app.pickedShown ? "stash.picked.all" : "stash.picked.only"), glyph: .check,
                     selected: app.pickedShown) { app.pickedShown.toggle() }
    }

    private var export: StashExport { StashExport(app: app, appearance: appearance) }

    private var picked: [Item] {
        allItems.filter { app.picked.contains($0.position) }.sorted { app.sortOption.areInIncreasingOrder($0, $1) }
    }

    private var bar: some View {
        SelectionBar(count: Text(verbatim: appearance.format("chrome.selection.count", Format.number(app.picked.count))), actions: [
            SelectionBarAction(id: "less", label: appearance.text("stash.picked.less")) { _ in book(-1) },
            SelectionBarAction(id: "more", label: appearance.text("stash.picked.more")) { _ in book(1) },
            SelectionBarAction(id: "basket", label: appearance.text("stash.picked.basket")) { $0.showMenu(basketEntries) },
            SelectionBarAction(id: "status", label: appearance.text("stash.picked.status")) { $0.showMenu(statusEntries) },
            SelectionBarAction(id: "checkout", label: appearance.text("stash.picked.checkout")) { $0.showMenu(checkoutEntries) },
        ]) { app.clearPicked() }
        .padding(.horizontal, Raster.listInset)
        .padding(.bottom, Raster.listInset)
    }

    private var checkoutEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.head(id: "picked.checkout.head", label: appearance.text("stash.picked.checkout"))]
        entries += (session?.assembly.checkout.targets ?? []).map { target in
            .row(MenuItem(id: "picked.checkout." + target.id, label: Text(verbatim: target.label())) { checkout(to: target) })
        }
        entries.append(.separator(id: "picked.checkout.separator"))
        return entries + export.entries(picked: picked)
    }

    private func checkout(to target: CheckoutTarget) {
        app.trace("picked.checkout")
        let pieces = picked.map { item in
            CheckoutPiece(picture: item.pictureURL(app.images), roles: ItemRoleEngine.values(of: item), origin: app.datasetName,
                          reference: app.datasetID + ":" + String(item.position))
        }
        app.notify(Phrase("stash.picked.checkoutDone", count: target.run(pieces), target.label()))
    }

    private var basketEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.head(id: "picked.basket.head", label: appearance.text("stash.picked.basket"))]
        entries += baskets.map { basket in
            .row(MenuItem(id: "picked.basket." + basket.uid.uuidString,
                          label: Text(verbatim: basket.name.isEmpty ? appearance.string("stash.unnamed") : basket.name)) { putInBasket(basket) })
        }
        entries.append(.separator(id: "picked.basket.separator"))
        entries.append(.row(MenuItem(id: "picked.basket.new", label: appearance.text("stash.picked.basketNew")) {
            putInBasket(BasketStore.create(named: appearance.format("stash.basket.numbered", Format.number(baskets.count + 1)), context: context))
        }))
        return entries
    }

    private func putInBasket(_ basket: Basket) {
        let dropper = ItemDropAction(items: allItems, baskets: baskets + (baskets.contains(basket) ? [] : [basket]), basketLines: basketLines,
                                   projects: projects, projectLines: projectLines, context: context, app: app)
        if dropper.drop(picked.map(\.position), on: .basket(basket.uid)) { app.clearPicked() }
    }

    private func book(_ delta: Int) {
        app.trace("picked.book")
        var booked: [Item] = []
        var failure: Phrase?
        for item in picked {
            do {
                try StockEngine.adjust(item, by: delta, context: context)
                booked.append(item)
            } catch {
                failure = failure ?? Phrase(error)
            }
        }
        let done = Phrase(delta > 0 ? "stash.picked.moreDone" : "stash.picked.lessDone", count: booked.count)
        let told = failure.map { .joined([done, $0], separator: " \u{00B7} ") } ?? done
        guard !booked.isEmpty else { return app.notify(told) }
        app.notify(told) { [context, app] in
            var undoFailure: (any Error)?
            for item in booked {
                do { try StockEngine.undoLast(item, context: context) } catch { undoFailure = undoFailure ?? error }
            }
            if let undoFailure { app.fail(undoFailure) }
        }
    }

    private var statusEntries: [MenuEntry] {
        [.head(id: "picked.status.head", label: appearance.text("stash.picked.status"))] + ItemStatus.allCases.map { status in
            .row(MenuItem(id: "picked.status." + status.rawValue, label: Text(verbatim: appearance.string(status.key))) { setStatus(status) })
        }
    }

    private func setStatus(_ status: ItemStatus) {
        app.trace("picked.status")
        let before = picked.filter { ItemStore.accepts($0, status) }.map { ($0, $0.statusRaw) }
        for (item, _) in before { item.status = status }
        context.saveLogged()
        app.notify(Phrase("stash.picked.statusDone", count: before.count, appearance.string(status.key))) { [context] in
            for (item, raw) in before { item.statusRaw = raw }
            context.saveLogged()
        }
    }
}
