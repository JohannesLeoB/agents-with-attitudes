import SwiftUI

struct ItemListView: View {
    let items: [Item]
    let title: String
    @Binding var selectedPosition: Int?

    var body: some View {
        List(selection: $selectedPosition) {
            ForEach(items) { item in
                ItemRow(item: item).tag(item.position)
            }
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("Keine Treffer", systemImage: "magnifyingglass",
                                       description: Text("Passe Suche oder Filter an."))
            }
        }
        .navigationTitle(title)
        .navigationSubtitle("\(items.count) Artikel")
        .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 480)
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        HStack(spacing: 10) {
            ItemThumbnail(item: item, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                    .lineLimit(2)
                HStack(spacing: 4) {
                    Text("#\(item.position) · \(item.container)")
                    Text("·")
                    Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText)
                }
                .font(.alfaSmall)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: 4)
            VoltageBadge(volts: item.voltageV)
        }
        .padding(.vertical, Tok.Space.step2)
    }
}
