import Chrome
import Design
import SwiftData
import SwiftUI

struct ItemPickList: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    let excluded: Set<Int>
    @Binding var selected: Int?
    @State private var query = ""

    private var candidates: [Item] {
        let tokens = SearchEngine.splitTokens(query)
        return items.filter { !excluded.contains($0.position) && SearchEngine.matches($0, tokens: tokens) }
    }

    var body: some View {
        VStack(spacing: Raster.listInset) {
            InputField(text: $query, placeholder: appearance.text("stash.search.label"), labelKey: "stash.search.label")
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(candidates) { item in
                        LaneRow(path: StashGlyph.path(MainCategory.symbol(for: item.mainCategory)),
                                label: Text(verbatim: "#\(item.position) \(item.name)"), selected: selected == item.position) {
                            selected = item.position
                        }
                    }
                }
            }
            .frame(minHeight: 200)
        }
    }
}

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
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Teil zur Stückliste").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            Text("Baugruppe: #\(parent.position) \(parent.name)").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
            ItemPickList(items: items, excluded: existing.union([parent.position]), selected: $selected)
            Stepper("Menge je Baugruppe: \(qty)", value: $qty, in: 1...10_000).font(.face(Tokens.TextSize.body))
            HStack {
                Spacer()
                TextButton(label: Text(verbatim: "Abbrechen"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: Text(verbatim: "Hinzufügen"), kind: .accent) { add() }.keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: 460, height: 500)
    }

    private func add() {
        guard let selected else { return }
        context.insert(BomLine(parentPosition: parent.position, childPosition: selected, qty: qty))
        context.saveLogged()
        dismiss()
    }
}
