import Chrome
import Design
import Shell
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
        var marks = [place("all", .grid, SidebarFilter.all.title, .items(.all))]
        for name in DatasetShape.groups(of: items) {
            marks.append(place("group." + name, .folder, name, .items(.category(name))))
        }
        for basket in baskets {
            marks.append(place("basket." + basket.uid.uuidString, .inbox, basket.name, .basket(basket.uid)))
        }
        for project in projects {
            marks.append(place("project." + project.uid.uuidString, .board, project.title, .project(project.uid)))
        }
        return Array(marks.prefix(room - 1))
    }

    private func place(_ id: String, _ glyph: Icon, _ help: String, _ target: Workspace) -> RailMark {
        RailMark(id: id, face: .icon(glyph), help: Text(verbatim: help), selected: app.workspace == target) {
            app.workspace = target
            desk?.unfold(.center)
        }
    }

    private var newItem: RailMark {
        RailMark(id: "item.new", face: .icon(.compose), help: appearance.text("stash.deck.newItem"), selected: false, accent: true) {
            var filter = SidebarFilter.all
            if case .items(let current) = app.workspace { filter = current }
            ItemActions.add(items: items, filter: filter, context: context, app: app)
            desk?.unfold(.trailing)
        }
    }

    private var rows: [RailMark] {
        guard case .items(let filter) = app.workspace else { return [] }
        let shown = SearchEngine.visibleItems(items, filter: filter, query: app.search, sort: app.sortOption)
        return shown.prefix(room).map(itemMark)
    }

    private var front: [RailMark] {
        guard let item = items.first(where: { $0.position == app.selectedPosition }) else { return [newItem] }
        return [itemMark(item)]
    }

    private func itemMark(_ item: Item) -> RailMark {
        let name = item.name.isEmpty ? String(item.position) : item.name
        let initials = String(name.split(separator: " ").prefix(2).compactMap(\.first))
        return RailMark(id: "item." + String(item.position), face: .text(initials.uppercased()), help: Text(verbatim: name),
                        selected: app.selectedPosition == item.position, dot: item.isBelowMinimum) {
            app.select(item.position)
            desk?.unfold(.trailing)
        }
    }
}
