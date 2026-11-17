import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct AddProjectPartSheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Teil für „\(project.name)“").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            ItemPickList(items: items, excluded: [], selected: $selected)
            Stepper("Menge: \(qty)", value: $qty, in: 1...100_000).font(.face(Tokens.TextSize.body))
            HStack {
                Spacer()
                TextButton(label: Text(verbatim: "Fertig"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: Text(verbatim: "Hinzufügen"), kind: .accent) {
                    guard let selected else { return }
                    app.trace("project.addpart")
                    do { try ProjectEngine.addItem(to: project, position: selected, qty: qty, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: 460, height: 520)
    }
}
