import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct StashRail: View {
    let lane: LaneKind
    let height: Double
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(\.modelContext) private var context
    @Environment(StashState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query(sort: \Project.created) private var projects: [Project]

    var body: some View {
        LaneRail(marks: marks)
    }

    private var marks: [RailMark] {
        switch lane {
        case .leading: places + [newItem]
        case .center: rows
        case .trailing: front
        }
    }

    private var room: Int {
        max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
    }

    private var places: [RailMark] {
        let places = StashPlaces(items: items, baskets: baskets, basketLines: [], projects: projects, projectLines: [], checkoutCount: 0,
                                 references: app.shelf?.projectReferences() ?? [], firstDataset: false, appearance: appearance)
        let shown = [places.all] + places.groups.filter { !$0.id.hasSuffix(".") } + places.basketPlaces + places.projectPlaces
            + [places.reorder, places.checkouts]
        return shown.prefix(room - 1).map { place in
            RailMark(id: place.id, face: place.named ? .text(Initials.from(place.title)) : .path(place.icon.path), help: Text(verbatim: place.title),
                     selected: app.workspace == place.target) {
                app.workspace = place.target
                desk?.unfold(.center)
            }
        }
    }

    private var newItem: RailMark {
        RailMark(id: "item.new", face: .icon(.compose), help: appearance.text("stash.deck.newItem"), selected: false, accent: true) {
            var filter = SidebarFilter.all
            if case .items(let current) = app.workspace { filter = current }
            ItemStore.add(items: items, filter: filter, name: appearance.string("stash.item.new"), context: context, app: app)
            desk?.unfold(.trailing)
        }
    }

    private var rows: [RailMark] {
        guard case .items(let filter) = app.workspace else { return [] }
        let shown = SearchEngine.visibleItems(items, filter: filter, query: app.search, sort: app.sortOption)
        return shown.prefix(room).map { itemMark($0) }
    }

    private var front: [RailMark] {
        let open = app.open.reversed().compactMap { position in items.first { $0.position == position } }
        guard !open.isEmpty else { return [newItem] }
        return open.prefix(room).map { itemMark($0, bring: true) }
    }

    private func itemMark(_ item: Item, bring: Bool = false) -> RailMark {
        let name = item.name.isEmpty ? String(item.position) : item.name
        return RailMark(id: "item." + String(item.position), face: .text(Initials.from(name)), help: Text(verbatim: name),
                        selected: app.selectedPosition == item.position, dot: item.isBelowMinimum) {
            if bring { app.bring(item.position) } else { app.select(item.position) }
            desk?.unfold(.trailing)
        }
    }
}
