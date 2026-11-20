import Chrome
import Shell
import Stash

@MainActor
struct StashPlaces {
    let items: [Item]
    let baskets: [Basket]
    let basketLines: [BasketLine]
    let projects: [Project]
    let projectLines: [ProjectLine]
    let checkoutCount: Int
    let references: [ProjectReference]
    let firstDataset: Bool
    let appearance: Appearance

    var all: StashPlace {
        StashPlace(id: "all", icon: SidebarFilter.all.icon, title: SidebarFilter.all.title(appearance), target: .items(.all), count: items.count)
    }

    var groupNames: [String] {
        let found = DatasetShape.groups(of: items)
        let base = firstDataset ? MainCategory.allCases.map(\.rawValue) + found.filter { MainCategory(rawValue: $0) == nil } : found
        return base + (DatasetShape.hasUngrouped(items) ? [""] : [])
    }

    var groups: [StashPlace] {
        groupNames.map { name in
            let filter = SidebarFilter.category(name)
            return StashPlace(id: "group." + name, icon: filter.icon, title: name.isEmpty ? appearance.string(ItemGroup.noneKey) : name,
                              target: .items(filter), count: items.filter(filter.matches).count, drop: .category(name),
                              named: MainCategory(rawValue: name) == nil)
        }
    }

    var basketPlaces: [StashPlace] {
        baskets.map { basket in
            StashPlace(id: "basket." + basket.uid.uuidString, icon: .basket,
                       title: basket.name.isEmpty ? appearance.string("stash.unnamed") : basket.name, target: .basket(basket.uid),
                       count: basketLines.filter { $0.basketUID == basket.uid }.count, drop: .basket(basket.uid))
        }
    }

    var projectPlaces: [StashPlace] {
        projects.map { project in
            StashPlace(id: "project." + project.uid.uuidString, icon: .hammer,
                       title: project.title(references, unnamed: appearance.string("stash.unnamed")), target: .project(project.uid),
                       count: ProjectEngine.lines(of: project, in: projectLines).count, drop: .project(project.uid))
        }
    }

    var reorder: StashPlace {
        let shortages = ProjectEngine.shortages(items: items, projects: projects, lines: projectLines)
        return StashPlace(id: "reorder", icon: .cart, title: appearance.string("stash.reorder.title"), target: .reorder,
                          count: ReorderEngine.lines(items: items, projectShortages: shortages).count)
    }

    var checkouts: StashPlace {
        StashPlace(id: "checkouts", icon: .inbox, title: appearance.string("stash.checkouts.title"), target: .checkouts, count: checkoutCount)
    }
}
