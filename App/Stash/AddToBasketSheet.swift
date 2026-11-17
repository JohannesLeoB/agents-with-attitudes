import Chrome
import Core
import Design
import Shell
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
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Artikel in „\(basket.name)“").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            ItemPickList(items: items, excluded: [], selected: $selected)
            Stepper("Menge: \(qty)", value: $qty, in: 1...100_000).font(.face(Tokens.TextSize.body))
            HStack {
                Spacer()
                TextButton(label: Text(verbatim: "Fertig"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: Text(verbatim: "In den Korb"), kind: .accent) {
                    if let selected, let item = items.first(where: { $0.position == selected }) {
                        BasketStore.add(item, to: basket, qty: qty, context: context)
                    }
                }
                .keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: 460, height: 520)
    }
}
