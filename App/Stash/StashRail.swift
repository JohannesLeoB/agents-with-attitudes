import Chrome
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
    @Environment(AppState.self) private var app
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
        var marks = [place("all", "square.grid.2x2", SidebarFilter.all.title(appearance), .items(.all))]
        for name in DatasetShape.groups(of: items) {
            let known = MainCategory(rawValue: name) != nil
            marks.append(place("group." + name, known ? .path(symbol(MainCategory.symbol(for: name))) : .text(initials(name)), name,
                               .items(.category(name))))
        }
        for basket in baskets {
            marks.append(place("basket." + basket.uid.uuidString, "basket", basket.name, .basket(basket.uid)))
        }
        for project in projects {
            marks.append(place("project." + project.uid.uuidString, "hammer", project.title(app.shelf?.projectReferences() ?? []), .project(project.uid)))
        }
        marks.append(place("reorder", "cart", appearance.string("stash.reorder.title"), .reorder))
        marks.append(place("receipts", "tray.full", appearance.string("stash.receipts.title"), .receipts))
        return Array(marks.prefix(room - 1))
    }

    private func symbol(_ name: String) -> IconPath {
        StashGlyph.path(name) ?? Icon.folder.path
    }

    private func initials(_ name: String) -> String {
        String(name.split(separator: " ").prefix(2).compactMap(\.first)).uppercased()
    }

    private func place(_ id: String, _ name: String, _ help: String, _ target: Workspace) -> RailMark {
        place(id, .path(symbol(name)), help, target)
    }

    private func place(_ id: String, _ face: MarkFace, _ help: String, _ target: Workspace) -> RailMark {
        RailMark(id: id, face: face, help: Text(verbatim: help), selected: app.workspace == target) {
            app.workspace = target
            desk?.unfold(.center)
        }
    }

    private var newItem: RailMark {
        RailMark(id: "item.new", face: .icon(.compose), help: appearance.text("stash.deck.newItem"), selected: false, accent: true) {
            var filter = SidebarFilter.all
            if case .items(let current) = app.workspace { filter = current }
            ItemStore.add(items: items, filter: filter, context: context, app: app)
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
        return RailMark(id: "item." + String(item.position), face: .text(initials(name)), help: Text(verbatim: name),
                        selected: app.selectedPosition == item.position, dot: item.isBelowMinimum) {
            if bring { app.bring(item.position) } else { app.select(item.position) }
            desk?.unfold(.trailing)
        }
    }
}
