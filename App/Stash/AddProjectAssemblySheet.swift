import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct AddProjectAssemblySheet: View {
    @Environment(\.appearance) private var appearance
    let project: Project
    let items: [Item]
    let allLines: [ProjectLine]
    let bom: [BomLine]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var count = 1

    private var assemblies: [Item] {
        let parents = Set(bom.map(\.parentPosition))
        return items.filter { parents.contains($0.position) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Baugruppe für „\(project.name)“").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            if assemblies.isEmpty {
                Text("Noch keine Baugruppe").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
                    .frame(maxWidth: .infinity, minHeight: CGFloat(Tokens.Size.emptyMinHeight), alignment: .center)
            } else {
                ItemPickList(items: assemblies, excluded: [], selected: $selected)
                Stepper("Anzahl: \(count)", value: $count, in: 1...10_000).font(.face(Tokens.TextSize.body))
            }
            HStack {
                Spacer()
                TextButton(label: appearance.text("stash.sheet.done"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: appearance.text("stash.project.takeParts"), kind: .accent) {
                    guard let selected, let parent = items.first(where: { $0.position == selected }) else { return }
                    app.trace("project.addassembly")
                    do { try ProjectEngine.addAssembly(to: project, parent: parent, count: count, bom: bom, items: items, lines: allLines, context: context); context.saveLogged() }
                    catch { app.fail(error) }
                }
                .keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: CGFloat(Tokens.Size.sheetWidth), height: CGFloat(Tokens.Size.sheetHeight))
    }
}
