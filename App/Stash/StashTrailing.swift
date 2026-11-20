import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct StashTrailing: View {
    @Environment(StashState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var checkouts: [Checkout]
    @Query private var checkoutLines: [CheckoutLine]

    private var stack: [Item] { app.open.compactMap { position in items.first { $0.position == position } } }

    var body: some View {
        Group {
            switch app.workspace {
            case .checkouts:
                if let checkout = checkouts.first(where: { $0.uid == app.selectedCheckoutUID }) {
                    CheckoutDetailView(checkout: checkout, lines: checkoutLines, items: items)
                } else {
                    overview
                }
            default:
                let stack = stack
                if let item = stack.last {
                    ItemDetailView(item: item, stack: stack, allItems: items, relations: relations)
                } else {
                    overview
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var overview: some View {
        OverviewView(items: items, relationCount: relations.count, basketCount: baskets.count, checkoutCount: checkouts.count)
    }
}
