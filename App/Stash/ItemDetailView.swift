import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct ItemDetailView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Bindable var item: Item
    let stack: [Item]
    let allItems: [Item]
    let relations: [Relation]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @State private var confirmDelete = false
    @State private var scrolled = false
    @State private var basketAnchor = AnchorBox()
    @State private var tabAnchor = AnchorBox()

    private var name: String { item.name.isEmpty ? appearance.string("stash.item.unnamed") : item.name }

    var body: some View {
        VStack(spacing: 0) {
            head
            CardStack(order: stack.map(\.position), overviewOpen: false) { position, depth in
                if let card = stack.first(where: { $0.position == position }) {
                    CardFace(depth: depth, lacquered: true, last: depth == stack.count - 1, bring: { app.bring(position) }) { ink in
                        cardHead(card, depth: depth, ink: ink)
                    } content: {
                        content
                    }
                }
            } overview: {
                EmptyView()
            }
        }
        .confirmationDialog("Artikel löschen?", isPresented: $confirmDelete) {
            Button("„\(item.name)“ löschen", role: .destructive) {
                ItemStore.delete(item, context: context, app: app)
            }
        } message: {
            Text("Pos \(item.position) mit Verlauf, Stückliste, Beziehungen und Anhängen wird entfernt.")
        }
    }

    @ViewBuilder
    private var content: some View {
        if app.isEditing {
            ItemEditorView(item: item, groups: DatasetShape.groups(of: allItems))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Raster.listInset) {
                    facts
                    switch app.detailTab {
                    case .master: MasterTab(item: item, allItems: allItems, isMain: app.datasetID == StashDataset.first.id)
                    case .stock: StockTab(item: item, allItems: allItems)
                    case .media: MediaTab(item: item)
                    case .parts: PartsTab(item: item, allItems: allItems, relations: relations)
                    case .history: HistoryTab(position: item.position)
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
            .id(item.position)
        }
    }

    private func cardHead(_ card: Item, depth: Int, ink: Color) -> some View {
        let title = card.name.isEmpty ? appearance.string("stash.item.unnamed") : card.name
        return CardHeader(front: depth == 0, ink: ink) {
            Text(verbatim: Initials.from(title))
        } title: {
            Text(verbatim: title)
                .designText(size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        } meta: {
            Text(verbatim: StashText.join(["#\(card.position)", card.countText(appearance)]))
                .font(.face(Tokens.TextSize.small))
                .foregroundStyle(ink)
                .lineLimit(1)
                .opacity(CardStackEngine.metaOpacity(depth: depth))
        } trailing: {
            if !app.pinned.contains(card.position) {
                CardHeadButton(help: appearance.string("card.pin"), glyph: .pin, ink: ink) { app.pin(card.position) }
            }
            CardHeadButton(help: appearance.string("card.close"), glyph: .close, ink: ink, fills: false) { app.close(card.position) }
        }
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, lane: .trailing, view: tabTool, fold: StashFold.lane(desk, .trailing, name)) {
            HeaderTitle(text: Text(verbatim: name), help: Text(verbatim: StashText.join([name, item.status.title])),
                        menuTitle: appearance.text("stash.item.status"), menu: { statusEntries })
        } actions: {
            SymbolButton(help: appearance.string("stash.item.basket"), glyph: .plus, customPath: StashGlyph.path("basket")) {
                basketAnchor.showMenu(basketEntries)
            }
            .background(AnchorMarker(box: basketAnchor))
            SymbolButton(help: appearance.string(app.isEditing ? "stash.item.done" : "stash.item.edit"), glyph: app.isEditing ? .check : .compose,
                         selected: app.isEditing) { toggleEdit() }
                .keyboardShortcut("e")
            SymbolButton(help: appearance.string(item.status.allowsDelete ? "stash.item.delete" : "stash.item.deleteLocked"), glyph: .trash,
                         disabled: !item.status.allowsDelete, tone: \.signal, hoverTone: \.signal) { confirmDelete = true }
        }
    }

    private var tabTool: HeadTool? {
        guard !app.isEditing else { return nil }
        let tab = app.detailTab
        return HeadTool(help: appearance.format("stash.view.named", tab.title), glyph: .docText, selected: tab != .master,
                        label: Text(verbatim: tab.title), anchor: tabAnchor) {
            tabAnchor.showMenu(DetailTab.allCases.map { option in
                .row(MenuItem(id: "tab." + option.rawValue, label: Text(verbatim: option.title),
                              check: app.detailTab == option ? appearance.text("stash.menu.check") : nil) { app.detailTab = option })
            })
        }
    }

    private var statusEntries: [MenuEntry] {
        [.head(id: "status.head", label: appearance.text("stash.item.status"))] + ItemStatus.allCases.map { status in
            .row(MenuItem(id: "status." + status.rawValue, label: Text(verbatim: status.title),
                          check: item.status == status ? appearance.text("stash.menu.check") : nil) {
                ItemStore.setStatus(item, to: status, context: context, app: app)
            })
        }
    }

    private var basketEntries: [MenuEntry] {
        guard !baskets.isEmpty else {
            return [.head(id: "basket.none", label: appearance.text("stash.item.noBasket"))]
        }
        return baskets.map { basket in
            .row(MenuItem(id: "basket." + basket.uid.uuidString,
                          label: Text(verbatim: basket.name.isEmpty ? appearance.string("stash.item.unnamed") : basket.name)) {
                BasketStore.add(item, to: basket, context: context)
                app.notify("In „\(basket.name)“ gelegt")
            })
        }
    }

    private var facts: some View {
        HStack(alignment: .top, spacing: Raster.markGap) {
            ItemThumbnail(item: item, size: Raster.head)
            VStack(alignment: .leading, spacing: Raster.listInset) {
                let line = StashText.join([item.sku, item.container])
                if !line.isEmpty {
                    Text(verbatim: line).designText(\.inkTertiary, size: Tokens.TextSize.small).lineLimit(2).textSelection(.enabled)
                }
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                    Badge(text: item.status.title, style: item.status == .active ? .quiet : .inverse, symbol: item.status.symbol)
                    VoltageBadge(volts: item.voltageV)
                    if item.condition == "defekt" { Badge(text: "defekt", style: .signal, symbol: "exclamationmark.triangle") }
                    if item.isBelowMinimum { Badge(text: "unter Minimum", style: .signal, symbol: "arrow.down.to.line") }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Raster.rowInset)
    }

    private func toggleEdit() {
        if app.isEditing {
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                app.fail(StashError.invalid("Die Bezeichnung ist ein Pflichtfeld."), title: "Noch nicht fertig")
                return
            }
            context.saveLogged()
            let twins = DuplicateEngine.matches(for: item, in: allItems)
            if !twins.isEmpty {
                let list = twins.prefix(3).map { "#\($0.position) \($0.name)" }.joined(separator: "\n")
                app.alert = AlertMessage(title: "Mögliche Dublette",
                                         text: "Gleiche Bezeichnung, EAN oder Hersteller-Nr. wie:\n\(list)\n\nGespeichert ist trotzdem.")
            }
        }
        app.isEditing.toggle()
    }
}

extension String {
    var capitalizedFirst: String { String(self.prefix(1)).uppercased() + String(self.dropFirst()) }
}
