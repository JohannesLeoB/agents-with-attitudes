import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct AddBomLineSheet: View {
    @Environment(\.appearance) private var appearance
    let parent: Item
    let items: [Item]
    var existing: Set<Int>

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        DialogSheet(title: appearance.text("stash.bom.addTitle"),
                    lead: Text(verbatim: appearance.format("stash.bom.lead", String(parent.position), parent.name)),
                    action: appearance.text("stash.sheet.add"), enabled: selected != nil, tall: true,
                    onClose: { dismiss() }, onAction: add) {
            VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ItemPickList(items: items, excluded: existing.union([parent.position]), selected: $selected)
                FieldRow(label: appearance.text("stash.bom.quantity"), line: false) { CountStepper(value: $qty, in: StockSteps.lineRange, label: appearance.text("stash.bom.quantity")) }
            }
        }
    }

    private func add() {
        guard let selected else { return }
        context.insert(BomLine(parentPosition: parent.position, childPosition: selected, qty: qty))
        context.saveLogged()
        dismiss()
    }
}
