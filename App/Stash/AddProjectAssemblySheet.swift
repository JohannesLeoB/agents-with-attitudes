import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct AddProjectAssemblySheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    let bom: [BomLine]
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var count = 1

    private var assemblies: [Item] {
        let parents = Set(bom.map(\.parentPosition))
        return items.filter { parents.contains($0.position) }
    }

    var body: some View {
        DialogSheet(title: Text(verbatim: appearance.format("stash.project.assemblyTitle", project.title(unnamed: appearance.string("stash.unnamed")))),
                    close: .done, action: appearance.text("stash.project.takeParts"), enabled: selected != nil, tall: true,
                    onClose: { dismiss() }, onAction: add) {
            if assemblies.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.project.noAssembly"), glyph: { Glyph(.hammer) })
            } else {
                VStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                    ItemPickList(items: assemblies, excluded: [], selected: $selected)
                    FieldRow(label: appearance.text("stash.field.count"), line: false) { CountStepper(value: $count, in: StockSteps.lineRange, label: appearance.text("stash.field.count")) }
                }
            }
        }
    }

    private func add() {
        guard let selected, let parent = items.first(where: { $0.position == selected }) else { return }
        app.trace("project.addassembly")
        do {
            try ProjectEngine.addAssembly(to: project, parent: parent, count: count, bom: bom, items: items, lines: allLines, context: context)
            if context.saveLogged() { self.selected = nil }
        } catch { app.fail(error) }
    }
}
