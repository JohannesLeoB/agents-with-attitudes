import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct SidebarView: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    let baskets: [Basket]
    let basketLines: [BasketLine]
    let checkoutCount: Int
    let projects: [Project]
    let projectLines: [ProjectLine]

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.session) private var session
    @Environment(\.laneVisibleWidth) private var visibleWidth
    @State private var openGroup: SidebarSection? = .categories
    @State private var springLoad: Task<Void, Never>?

    private var places: StashPlaces {
        StashPlaces(items: items, baskets: baskets, basketLines: basketLines, projects: projects, projectLines: projectLines,
                    checkoutCount: checkoutCount, references: app.shelf?.projectReferences() ?? [], appearance: appearance)
    }

    private var containers: [String] {
        Set(items.map(\.container)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func subcategories(of main: String) -> [String] {
        Set(items.filter { $0.mainCategory == main }.map(\.subcategory)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func insideSub(_ main: String) -> Bool {
        if case .items(.subcategory(let name, _)) = app.workspace { return name == main }
        return false
    }

    private func count(_ filter: SidebarFilter) -> Int { items.filter(filter.matches).count }

    private var activeChecks: [PackCheck] { app.checks.filter { check in items.contains { SidebarFilter.check(check).matches($0) } } }

    private func isSelected(_ workspace: Workspace) -> Bool { app.workspace == workspace }

    var body: some View {
        list
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { app.stage.leadingFrame = $0 }
        .onChange(of: visibleWidth, initial: true) { _, width in app.stage.leadingVisibleWidth = width }
        .onChange(of: places.groupNames) { leaveVanishedGroup() }
        .onChange(of: app.checks) { _, checks in
            if case .items(.check(let check)) = app.workspace, !checks.contains(check) { app.workspace = .items(.all) }
        }
        .onChange(of: app.stage.choice) { _, choice in openWhileDragging(choice) }
    }

    private func openWhileDragging(_ choice: DragChoice<DragTarget>) {
        springLoad?.cancel()
        guard case .target(.group(let raw)) = choice, let section = SidebarSection(rawValue: raw), openGroup != section else { return }
        springLoad = Task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.springLoad))
            guard !Task.isCancelled, app.stage.choice == choice else { return }
            withAnimation(appearance.ease(Tokens.Duration.expand)) { openGroup = section }
        }
    }

    private func leaveVanishedGroup() {
        let name: String
        switch app.workspace {
        case .items(.category(let main)), .items(.subcategory(let main, _)): name = main
        default: return
        }
        if !places.groupNames.contains(name) { app.workspace = .items(.all) }
    }

    private var list: some View {
        let places = self.places
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                row(places.all)

                group(.categories) {
                    ForEach(places.groups) { place in
                        row(place)
                        if case .items(.category(let name)) = place.target, app.openCategories.contains(name) || insideSub(name) {
                            ForEach(subcategories(of: name), id: \.self) { sub in
                                let child = SidebarFilter.subcategory(name, sub)
                                row(StashPlace(id: place.id + "." + sub, icon: place.icon, title: sub, target: .items(child),
                                               count: count(child), drop: .subcategory(name, sub)), level: 1)
                            }
                        }
                    }
                }

                group(.filters) {
                    smart(.belowMinimum)
                    smart(.withVoltage)
                    smart(.uncertainQuantity)
                    smart(.lowConfidence)
                    smart(.defect)
                    smart(.withoutPicture)
                    ForEach(ItemStatus.allCases) { smart(.status($0)) }
                }

                let checks = activeChecks
                if !checks.isEmpty {
                    group(.checks) { ForEach(checks) { smart(.check($0)) } }
                }

                if !containers.isEmpty {
                    group(.containers) {
                        ForEach(containers, id: \.self) { name in
                            row(StashPlace(id: "container." + name, icon: SidebarFilter.container(name).icon, title: name,
                                           target: .items(.container(name)), count: count(.container(name)), drop: .container(name)))
                        }
                    }
                }

                group(.baskets, add: ("stash.basket.new", addBasket)) {
                    ForEach(places.basketPlaces) { place in
                        row(place) {
                            [.row(MenuItem(id: "basket.delete", label: appearance.text("stash.basket.delete"), danger: true) { delete(place.target) })]
                        }
                    }
                }

                group(.projects, add: ("stash.project.new", addProject)) {
                    ForEach(places.projectPlaces) { row($0) }
                }

                let targets = session?.assembly.checkout.targets ?? []
                if !targets.isEmpty {
                    group(.checkout) {
                        ForEach(targets) { target in checkout(target) }
                    }
                }

                row(places.reorder)
                row(places.checkouts)
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.hidden)
        .scrollEdge()
    }

    private func addProject() {
        app.trace("project.add")
        let project = Project(name: appearance.format("stash.project.numbered", Format.number(projects.count + 1)))
        context.insert(project)
        context.saveLogged()
        openGroup = .projects
        app.workspace = .project(project.uid)
    }

    private func group<Content: View>(_ section: SidebarSection, add: (String, () -> Void)? = nil, @ViewBuilder content: () -> Content) -> some View {
        let open = openGroup == section
        let title = appearance.string(section.key)
        let toggle = { withAnimation(appearance.ease(Tokens.Duration.expand)) { openGroup = open ? nil : section } }
        return VStack(alignment: .leading, spacing: 0) {
            FoldHead(text: Text(verbatim: title), open: open, help: title, toggle: toggle) {
                if let add {
                    SymbolButton(help: appearance.string(add.0), glyph: .plus, side: Tokens.Size.chipHeight, action: add.1)
                }
            }
            .itemDropTarget(accepts: false, springLoaded: { withAnimation(appearance.ease(Tokens.Duration.expand)) { openGroup = section } }) { _ in false }
            .dragSpot(.group(section.rawValue))
            if open { content() }
        }
    }

    private func smart(_ filter: SidebarFilter) -> some View {
        row(StashPlace(id: "filter." + filter.title(appearance), icon: filter.icon, title: filter.title(appearance), target: .items(filter),
                       count: count(filter)), attention: filter.wantsAttention)
    }

    private var dropper: ItemDropAction {
        ItemDropAction(items: items, baskets: baskets, basketLines: basketLines, projects: projects, projectLines: projectLines,
                     context: context, app: app)
    }

    private func row(_ place: StashPlace, level: Int = 0, attention: Bool = false, menu: (() -> [MenuEntry])? = nil) -> some View {
        let target = place.target
        let drop = place.drop
        return SidebarRow(icon: place.icon, title: place.title, count: place.count, selected: isSelected(target), attention: attention, level: level,
                          menu: menu) {
            if case .items(.category(let name)) = target {
                if isSelected(target), app.openCategories.contains(name) {
                    app.openCategories.remove(name)
                } else {
                    app.openCategories.insert(name)
                }
            }
            app.workspace = target
            app.clearPicked()
            if case .items = target { app.search = "" }
        }
        .itemDropTarget(accepts: drop != nil) { positions in
            guard let drop else { return false }
            return dropper.drop(positions, on: drop)
        }
        .dragSpot(drop.map { .drop($0) })
    }

    private func checkout(_ target: CheckoutTarget) -> some View {
        let export = StashExport(app: app, appearance: appearance)
        let picked = items.filter { app.picked.contains($0.position) }
        return SidebarRow(icon: .export, title: target.label(), count: 0, selected: false, attention: false, level: 0, menu: nil) {
            if !picked.isEmpty { export.send(picked, to: target) }
        }
        .itemDropTarget { positions in
            let dropped = items.filter { positions.contains($0.position) }
            guard !dropped.isEmpty else { return false }
            export.send(dropped, to: target)
            return true
        }
        .dragSpot(.checkout(target.id))
    }

    private func addBasket() {
        let basket = BasketStore.create(named: appearance.format("stash.basket.numbered", Format.number(baskets.count + 1)), context: context)
        openGroup = .baskets
        app.workspace = .basket(basket.uid)
    }

    private func delete(_ target: Workspace) {
        guard case .basket(let uid) = target, let basket = baskets.first(where: { $0.uid == uid }) else { return }
        BasketStore.delete(basket, context: context)
        if app.workspace == target { app.workspace = .items(.all) }
    }
}
