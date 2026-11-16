import SwiftUI
import SwiftData

struct ItemTableView: View {
    let items: [Item]

    @Environment(AppState.self) private var app
    @SceneStorage("tableColumns") private var columns: TableColumnCustomization<Item>
    @State private var sortOrder: [KeyPathComparator<Item>] = [KeyPathComparator(\Item.position)]

    private var extraKeys: [String] { Item.extraColumns(of: items) }

    @TableColumnBuilder<Item, Never>
    private var extraColumns: some TableColumnContent<Item, Never> {
        TableColumnForEach(extraKeys, id: \.self) { key in
            TableColumn(key) { (item: Item) in
                Text(item.extraFields[key] ?? "").font(.alfaSmall).foregroundStyle(Tok.C.ink2).lineLimit(1)
            }
            .customizationID("extra_\(key)")
        }
    }

    @TableColumnBuilder<Item, KeyPathComparator<Item>>
    private var mainColumns: some TableColumnContent<Item, KeyPathComparator<Item>> {
        TableColumn("Bild") { item in ItemThumbnail(item: item, size: 26) }
            .width(34)
            .customizationID("bild")
        TableColumn("Pos", value: \.position) { item in
            Text("\(item.position)").font(.alfaSmall).monospacedDigit().foregroundStyle(Tok.C.ink3)
        }
        .width(min: 30, ideal: 36, max: 56)
        .customizationID("pos")
        TableColumn("Bezeichnung", value: \.name) { item in
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .itemDraggable(item)
        }
        .width(min: 90, ideal: 150)
        .customizationID("name")
        TableColumn("Menge", value: \.quantity) { item in
            Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText)
                .font(.alfaSmall).monospacedDigit()
                .foregroundStyle(item.isBelowMinimum ? Tok.C.signal : Tok.C.ink2)
                .lineLimit(1)
        }
        .width(min: 58, ideal: 78)
        .customizationID("menge")
        TableColumn("Container", value: \.container) { item in
            Text(item.container).font(.alfaSmall).foregroundStyle(Tok.C.ink2).lineLimit(1)
        }
        .customizationID("container")
        TableColumn("Kategorie", value: \.mainCategory) { item in
            Text(item.mainCategory).font(.alfaSmall).foregroundStyle(Tok.C.ink2).lineLimit(1)
        }
        .customizationID("kategorie")
    }

    @TableColumnBuilder<Item, KeyPathComparator<Item>>
    private var moreColumns: some TableColumnContent<Item, KeyPathComparator<Item>> {
        TableColumn("Spannung") { item in VoltageBadge(volts: item.voltageV) }
            .width(min: 56, ideal: 70)
            .customizationID("spannung")
            .defaultVisibility(DatasetShape.hasElectrical(items) ? .automatic : .hidden)
        TableColumn("Status", value: \.statusRaw) { item in
            Text(item.status.title).font(.alfaSmall).foregroundStyle(item.status == .active ? Tok.C.ink3 : Tok.C.ink)
        }
        .width(min: 60, ideal: 80)
        .customizationID("status")
        TableColumn("Hersteller", value: \.manufacturer) { item in
            Text(item.manufacturer).font(.alfaSmall).foregroundStyle(Tok.C.ink2).lineLimit(1)
        }
        .customizationID("hersteller")
        .defaultVisibility(.hidden)
        TableColumn("EAN", value: \.ean) { item in
            Text(item.ean).font(.alfaSmall).monospacedDigit().foregroundStyle(Tok.C.ink2).lineLimit(1)
        }
        .customizationID("ean")
        .defaultVisibility(.hidden)
    }

    private var sorted: [Item] { items.sorted(using: sortOrder) }

    private var selection: Binding<PersistentIdentifier?> {
        Binding(
            get: { items.first { $0.position == app.selectedPosition }?.persistentModelID },
            set: { id in
                app.select(items.first { $0.persistentModelID == id }?.position)
                app.reveal(false)
            }
        )
    }

    var body: some View {
        Table(sorted, selection: selection, sortOrder: $sortOrder, columnCustomization: $columns) {
            mainColumns
            moreColumns
            extraColumns
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self, menu: { _ in EmptyView() }, primaryAction: { _ in app.reveal(true) })
        .scrollContentBackground(.hidden)
        .font(.alfaBody)
    }
}
