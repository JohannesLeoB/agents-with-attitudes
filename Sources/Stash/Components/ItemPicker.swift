import SwiftUI

struct ItemPickList: View {
    let items: [Item]
    let excluded: Set<Int>
    @Binding var selected: Int?
    @State private var query = ""

    private var candidates: [Item] {
        let tokens = SearchEngine.splitTokens(query)
        return items.filter { !excluded.contains($0.position) && SearchEngine.matches($0, tokens: tokens) }
    }

    var body: some View {
        VStack(spacing: Tok.Space.step8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Tok.C.ink3)
                TextField("Artikel suchen", text: $query).textFieldStyle(.plain).font(.alfaBody)
            }
            .padding(.horizontal, Tok.Space.step8)
            .frame(height: Tok.Space.step28)
            .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.notice, style: .continuous))

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(candidates) { item in
                        HStack(spacing: Tok.Space.step8) {
                            ItemThumbnail(item: item, size: 26)
                            Text("#\(item.position) \(item.name)").font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Tok.Space.step8)
                        .frame(height: Tok.Size.rowHeight)
                        .contentShape(Rectangle())
                        .rowBackground(selected: selected == item.position)
                        .onTapGesture { selected = item.position }
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .frame(minHeight: 200)
        }
    }
}

struct AddBomLineSheet: View {
    let parent: Item
    let items: [Item]
    var existing: Set<Int>

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Teil zur Stückliste").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            Text("Baugruppe: #\(parent.position) \(parent.name)").font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(1)
            ItemPickList(items: items, excluded: existing.union([parent.position]), selected: $selected)
            Stepper("Menge je Baugruppe: \(qty)", value: $qty, in: 1...10_000).font(.alfaBody)
            HStack {
                Spacer()
                Button("Abbrechen") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("Hinzufügen") { add() }.buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 460, height: 500)
    }

    private func add() {
        guard let selected else { return }
        context.insert(BomLine(parentPosition: parent.position, childPosition: selected, qty: qty))
        context.saveLogged()
        dismiss()
    }
}
