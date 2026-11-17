import Shell
import Chrome
import Core
import Design
import SwiftUI
import SwiftData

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
                ItemActions.delete(item, context: context, app: app)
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
                ItemActions.setStatus(item, to: status, context: context, app: app)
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
                BasketActions.add(item, to: basket, context: context)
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

private struct MasterTab: View {
    @Bindable var item: Item
    let allItems: [Item]
    let isMain: Bool
    @Environment(AppState.self) private var app

    private var source: String? { app.link.map { StashText.join([$0.kindTitle, $0.tableName]) } }

    private var origins: [String: ValueOrigin] { OriginEngine.origins(of: item, mapping: app.profile, source: source) }

    private func origin(_ role: SourceRole, in origins: [String: ValueOrigin]) -> ValueOrigin? {
        let taken = OriginEngine.takenOrigins(of: item)[role]
        if let taken, taken.locallyChanged == false { return taken }
        return app.profile?.column(for: role).flatMap { origins[$0] } ?? taken
    }

    private var showsElectrical: Bool {
        isMain ? (item.voltageV != nil || item.currentA != nil || !item.electricalParameters.isEmpty)
            : (item.hasElectrical || DatasetShape.hasElectrical(allItems))
    }

    private var showsDimensions: Bool {
        isMain ? (!item.dimensionsNote.isEmpty || !dimensionText.isEmpty || item.pitchMM != nil)
            : (item.hasDimensions || item.pitchMM != nil || DatasetShape.hasDimensions(allItems))
    }

    var body: some View {
        let origins = origins
        if showsElectrical {
            SectionCard(title: "Elektrik", symbol: "bolt") {
                InfoRow(label: "Spannung", value: item.voltageV.map { "\(NumberText.format($0)) V" } ?? "", origin: origin(.voltage, in: origins))
                InfoRow(label: "Nennstrom", value: item.currentA.map { "\(NumberText.format($0)) A" } ?? "", origin: origin(.current, in: origins))
                InfoRow(label: "Parameter", value: item.electricalParameters, origin: origin(.electrical, in: origins))
            }
        }
        if showsDimensions {
            SectionCard(title: "Maße & Bauform", symbol: "ruler") {
                InfoRow(label: "Bauform", value: item.dimensionsNote, origin: origin(.dimensions, in: origins))
                InfoRow(label: "Abmessungen", value: dimensionText)
                InfoRow(label: "Rastermaß", value: item.pitchMM.map { "\(NumberText.format($0)) mm" } ?? "", origin: origin(.pitch, in: origins))
            }
        }
        SectionCard(title: "Identifikation", symbol: "barcode") {
            InfoRow(label: "Artikelnummer", value: item.sku)
            InfoRow(label: "Kategorie", value: [item.mainCategory, item.subcategory].filter { !$0.isEmpty }.joined(separator: " › "),
                    origin: origin(.group, in: origins))
            InfoRow(label: "Hersteller", value: item.manufacturer, origin: origin(.maker, in: origins))
            InfoRow(label: "Typ / Modell", value: item.modelType, origin: origin(.model, in: origins))
            InfoRow(label: "Hersteller-Nr.", value: item.manufacturerNumber, origin: origin(.makerNumber, in: origins))
            InfoRow(label: "EAN", value: item.ean, origin: origin(.barcode, in: origins))
            InfoRow(label: "Zustand", value: item.condition, origin: origin(.condition, in: origins))
            InfoRow(label: "Konfidenz", value: item.confidence, origin: origin(.confidence, in: origins))
            InfoRow(label: "Quellfoto", value: item.photoSource, origin: origin(.photoSource, in: origins))
        }
        if !item.extraFields.isEmpty {
            SectionCard(title: "Weitere Felder", symbol: "list.bullet") {
                ForEach(item.extraFields.sorted(by: { $0.key < $1.key }), id: \.key) { InfoRow(label: $0.key, value: $0.value, origin: origins[$0.key]) }
            }
        }
        if !item.tagList.isEmpty {
            SectionCard(title: "Tags", symbol: "tag") {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) { ForEach(item.tagList, id: \.self) { Badge(text: $0) } }
            }
        }
        if let stamp = OriginEngine.decode(item.originJSON) {
            SectionCard(title: "Herkunft", symbol: "arrow.down.circle") {
                InfoRow(label: "Quelle", value: source ?? OriginEngine.title(stamp.src))
                InfoRow(label: "Datensatz-ID", value: stamp.rec ?? "")
                InfoRow(label: "Letzter Abgleich", value: OriginEngine.date(stamp.at).map(SyncStatus.clock) ?? "")
                InfoRow(label: "Lokal geändert", value: changedText(origins))
            }
        }
    }

    private func changedText(_ origins: [String: ValueOrigin]) -> String {
        let count = origins.values.filter(\.locallyChanged).count
        return count == 0 ? "" : (count == 1 ? "1 Feld" : "\(count) Felder")
    }

    private var dimensionText: String {
        let parts: [(String, Double?)] = [("B", item.widthMM), ("H", item.heightMM), ("T", item.depthMM), ("L", item.lengthMM)]
        return parts.compactMap { part in part.1.map { "\(part.0) \(NumberText.format($0)) mm" } }.joined(separator: " · ")
    }
}

extension String {
    var capitalizedFirst: String { String(self.prefix(1)).uppercased() + String(self.dropFirst()) }
}
