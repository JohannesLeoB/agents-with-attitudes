import AppKit
import Chrome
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
    @Query private var basketLines: [BasketLine]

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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if case .basket(let uid) = app.workspace, let basket = baskets.first(where: { $0.uid == uid }) {
                BasketFoot(basket: basket, lines: basketLines, items: items, checkouts: checkouts)
            }
        }
    }

    private var overview: some View {
        OverviewView(items: items, relationCount: relations.count, basketCount: baskets.count, checkoutCount: checkouts.count)
    }
}
