import Core
import Chrome
import Design
import SwiftUI
import SwiftData

struct SidebarView: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    let baskets: [Basket]
    let basketLines: [BasketLine]
    let checkoutCount: Int
    let projects: [Project]
    let projectLines: [ProjectLine]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.laneVisibleWidth) private var visibleWidth
    @State private var openGroup: String? = "Kategorien"
    @State private var springLoad: Task<Void, Never>?

    private var containers: [String] {
        Set(items.map(\.container)).filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var groups: [String] {
        let found = DatasetShape.groups(of: items)
        let base = app.datasetID == StashDataset.first.id
            ? MainCategory.allCases.map(\.rawValue) + found.filter { MainCategory(rawValue: $0) == nil }
            : found
        return base + (DatasetShape.hasUngrouped(items) ? [""] : [])
    }

    private func groupTitle(_ name: String) -> String { name.isEmpty ? DatasetShape.ungrouped : name }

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
        .onChange(of: groups) { leaveVanishedGroup() }
        .onChange(of: app.checks) { _, checks in
            if case .items(.check(let check)) = app.workspace, !checks.contains(check) { app.workspace = .items(.all) }
        }
        .onChange(of: app.stage.choice) { _, choice in openWhileDragging(choice) }
    }

    private func openWhileDragging(_ choice: DragChoice<DragTarget>) {
        springLoad?.cancel()
        guard case .target(.group(let title)) = choice, !isOpen(title) else { return }
        springLoad = Task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.springLoad))
            guard !Task.isCancelled, app.stage.choice == choice else { return }
            withAnimation(appearance.ease(Tokens.Duration.hover)) { openGroup = title }
        }
    }

    private func leaveVanishedGroup() {
        let name: String
        switch app.workspace {
        case .items(.category(let main)), .items(.subcategory(let main, _)): name = main
        default: return
        }
        if !groups.contains(name) { app.workspace = .items(.all) }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                row(.items(.all), symbol: "square.grid.2x2", title: "Alle Artikel", count: items.count)

                group("Kategorien") {
                    ForEach(groups, id: \.self) { name in
                        let filter = SidebarFilter.category(name)
                        row(.items(filter), symbol: MainCategory.symbol(for: name), title: groupTitle(name), count: count(filter), drop: .category(name))
                        if app.openCategories.contains(name) || insideSub(name) {
                            ForEach(subcategories(of: name), id: \.self) { sub in
                                let child = SidebarFilter.subcategory(name, sub)
                                row(.items(child), symbol: MainCategory.symbol(for: name), title: sub, count: count(child), level: 1, drop: .subcategory(name, sub))
                            }
                        }
                    }
                }

                group("Filter") {
                    smart(.belowMinimum)
                    smart(.withVoltage)
                    smart(.uncertainQuantity)
                    smart(.lowConfidence)
                    smart(.defect)
                    ForEach(ItemStatus.allCases) { smart(.status($0)) }
                }

                let checks = activeChecks
                if !checks.isEmpty {
                    group("Prüfen") { ForEach(checks) { smart(.check($0)) } }
                }

                if !containers.isEmpty {
                    group("Container") {
                        ForEach(containers, id: \.self) { name in
                            row(.items(.container(name)), symbol: "shippingbox", title: name, count: count(.container(name)), drop: .container(name))
                        }
                    }
                }

                group("Körbe", add: ("stash.basket.new", addBasket)) {
                    ForEach(baskets) { basket in
                        row(.basket(basket.uid), symbol: "basket", title: basket.name.isEmpty ? "Ohne Namen" : basket.name,
                            count: basketLines.filter { $0.basketUID == basket.uid }.count, drop: .basket(basket.uid))
                            .contextMenu {
                                Button("Korb löschen", role: .destructive) { delete(basket) }
                            }
                    }
                }

                group("Projekte", add: ("stash.project.new", addProject)) {
                    ForEach(projects) { project in
                        row(.project(project.uid), symbol: "hammer", title: project.title,
                            count: ProjectEngine.lines(of: project, in: projectLines).count, drop: .project(project.uid))
                    }
                }

                row(.reorder, symbol: "cart", title: "Nachbestellung", count: reorderCount)
                row(.receipts, symbol: "tray.full", title: "Ausgaben", count: checkoutCount)
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.hidden)
        .scrollEdge()
    }

    private var reorderCount: Int {
        ReorderEngine.lines(items: items, projectShortages: ProjectEngine.shortages(items: items, projects: projects, lines: projectLines)).count
    }

    private func addProject() {
        app.trace("project.add")
        let project = Project(name: "Projekt \(projects.count + 1)")
        context.insert(project)
        context.saveLogged()
        openGroup = "Projekte"
        app.workspace = .project(project.uid)
    }

    private func isOpen(_ title: String) -> Bool { openGroup == title }

    private func group<Content: View>(_ title: String, add: (String, () -> Void)? = nil, @ViewBuilder content: () -> Content) -> some View {
        let open = isOpen(title)
        let toggle = { withAnimation(appearance.ease(Tokens.Duration.chevron)) { openGroup = open ? nil : title } }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: Text(verbatim: title)) {
                if let add {
                    SymbolButton(help: appearance.string(add.0), glyph: .plus, side: Tokens.Size.chipHeight, action: add.1)
                }
                Disclosure(open: open, help: title, content: { EmptyView() }, action: toggle)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: toggle)
            .itemDropTarget(accepts: false, springLoaded: { withAnimation(appearance.ease(Tokens.Duration.chevron)) { openGroup = title } }) { _ in false }
            .dragSpot(.group(title))
            if open { content() }
        }
    }

    private func smart(_ filter: SidebarFilter) -> some View {
        row(.items(filter), symbol: filter.symbol, title: filter.title, count: count(filter), attention: filter.wantsAttention)
    }

    private var dropper: StashDropper {
        StashDropper(items: items, baskets: baskets, basketLines: basketLines, projects: projects, projectLines: projectLines,
                     context: context, app: app)
    }

    private func row(_ target: Workspace, symbol: String, title: String, count: Int, level: Int = 0, attention: Bool = false,
                     drop: DropTarget? = nil) -> some View {
        SidebarRow(symbol: symbol, title: title, count: count, selected: isSelected(target), attention: attention, level: level) {
            if case .items(.category(let name)) = target {
                if isSelected(target), app.openCategories.contains(name) {
                    app.openCategories.remove(name)
                } else {
                    app.openCategories.insert(name)
                }
            }
            app.workspace = target
            app.picked = []
            if case .items = target { app.search = "" }
        }
        .itemDropTarget(accepts: drop != nil) { positions in
            guard let drop else { return false }
            return dropper.drop(positions, on: drop)
        }
        .dragSpot(drop.map { .drop($0) })
    }

    private func addBasket() {
        let basket = Basket(name: "Korb \(baskets.count + 1)")
        context.insert(basket)
        context.saveLogged()
        openGroup = "Körbe"
        app.workspace = .basket(basket.uid)
    }

    private func delete(_ basket: Basket) {
        for line in basketLines where line.basketUID == basket.uid { context.delete(line) }
        context.delete(basket)
        context.saveLogged()
        if app.workspace == .basket(basket.uid) { app.workspace = .items(.all) }
    }
}

private struct SidebarRow: View {
    let symbol: String
    let title: String
    let count: Int
    let selected: Bool
    let attention: Bool
    var level = 0
    let action: () -> Void

    var body: some View {
        LaneRow(path: StashGlyph.path(symbol), label: Text(verbatim: title), selected: selected,
                count: count > 0 ? Format.number(count) : nil,
                countTone: selected ? \.onInverseSecondary : attention ? \.signal : \.inkTertiary, level: level, action: action)
    }
}
