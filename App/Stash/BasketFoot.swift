import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct BasketFoot: View {
    let basket: Basket
    let lines: [BasketLine]
    let items: [Item]
    let checkouts: [Checkout]

    @Environment(\.appearance) private var appearance
    @Environment(\.session) private var session
    @Environment(StashState.self) private var app
    @State private var anchor = AnchorBox()
    @State private var receipt = false

    private var mine: [BasketLine] { lines.filter { $0.basketUID == basket.uid }.sorted { $0.position < $1.position } }

    var body: some View {
        @Bindable var app = app
        VStack(alignment: .leading, spacing: 0) {
            Hairline()
            BlockHead(key: "stash.basket.view")
            FieldRow(label: appearance.text("stash.basket.layout")) {
                SegmentedControl(options: [SegmentOption(id: false, label: appearance.text("stash.basket.list")),
                                           SegmentOption(id: true, label: appearance.text("stash.basket.tiles"))],
                                 selection: $app.basketTiles)
                    .fixedSize()
            }
            BlockHead(key: "stash.picked.checkout")
            FieldRow(label: appearance.text("stash.basket.offer"), line: false, corner: true) {
                ChoiceButton(label: appearance.text("stash.basket.checkout"), entries: { entries }, anchor: anchor)
            }
        }
        .sheet(isPresented: $receipt) {
            CheckoutSheet(basket: basket, lines: mine, items: items, nextNumber: (checkouts.map(\.receiptNumber).max() ?? 0) + 1)
        }
    }

    private var entries: [MenuEntry] {
        let picked = mine.compactMap { line in items.first { $0.position == line.position } }
        guard !picked.isEmpty else { return [] }
        let first = MenuEntry.row(MenuItem(id: "basket.receipt", label: appearance.text("stash.basket.receipt")) { receipt = true })
        return StashExport(app: app, appearance: appearance).checkout(picked, targets: session?.assembly.checkout.targets ?? [], first: [first])
    }
}
