import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct StashCenter: View {
    @Environment(StashState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query private var checkouts: [Checkout]
    @Query private var checkoutLines: [CheckoutLine]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]
    @Query private var bom: [BomLine]

    var body: some View {
        Group {
            switch app.workspace {
            case .reorder:
                ReorderView(items: items, projects: projects, projectLines: projectLines)
            case .project(let uid):
                if let project = projects.first(where: { $0.uid == uid }) {
                    ProjectView(project: project, items: items, allLines: projectLines, bom: bom)
                } else {
                    Color.clear
                }
            case .items(let filter):
                MiddleLane(allItems: items, filter: filter, relations: relations)
            case .basket(let uid):
                if let basket = baskets.first(where: { $0.uid == uid }) {
                    BasketView(basket: basket, lines: basketLines, items: items, checkouts: checkouts)
                } else {
                    Color.clear
                }
            case .checkouts:
                CheckoutsView(checkouts: checkouts, lines: checkoutLines)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .modifier(StashAlerts())
    }
}
