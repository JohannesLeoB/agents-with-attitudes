import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct AddToBasketSheet: View {
    @Environment(\.appearance) private var appearance
    let basket: Basket
    let items: [Item]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        DialogSheet(title: Text(verbatim: appearance.format("stash.basket.addTitle", basket.name)), close: .done,
                    action: appearance.text("stash.basket.put"), enabled: selected != nil, tall: true,
                    onClose: { dismiss() }, onAction: add) {
            VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ItemPickList(items: items, excluded: [], selected: $selected)
                FieldRow(label: appearance.text("stash.field.quantity"), line: false) { CountStepper(value: $qty, in: StockSteps.lineRange, label: appearance.text("stash.field.quantity")) }
            }
        }
    }

    private func add() {
        guard let selected, let item = items.first(where: { $0.position == selected }) else { return }
        BasketStore.add(item, to: basket, qty: qty, context: context)
    }
}
