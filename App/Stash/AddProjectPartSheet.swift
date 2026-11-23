import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct AddProjectPartSheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        DialogSheet(title: Text(verbatim: appearance.format("stash.project.partTitle", project.title(unnamed: appearance.string("stash.unnamed")))),
                    close: .done, action: appearance.text("stash.sheet.add"), enabled: selected != nil, tall: true,
                    onClose: { dismiss() }, onAction: add) {
            VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ItemPickList(items: items, excluded: [], selected: $selected)
                FieldRow(label: appearance.text("stash.field.quantity"), line: false) { CountStepper(value: $qty, in: StockSteps.lineRange, label: appearance.text("stash.field.quantity")) }
            }
        }
    }

    private func add() {
        guard let selected else { return }
        app.trace("project.addpart")
        do {
            try ProjectEngine.addItem(to: project, position: selected, qty: qty, lines: allLines, context: context)
            if context.saveLogged() { self.selected = nil }
        } catch { app.fail(error) }
    }
}
