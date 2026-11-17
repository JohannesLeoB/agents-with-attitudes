import SwiftUI
import SwiftData

struct ItemDetailView: View {
    @Bindable var item: Item
    let allItems: [Item]
    let relations: [Relation]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @State private var confirmDelete = false

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            header
            if app.isEditing {
                ItemEditorView(item: item, groups: DatasetShape.groups(of: allItems))
            } else {
                AlfaSegmented(options: DetailTab.allCases, selection: $app.detailTab, title: { $0.title })
                    .padding(.horizontal, Tok.Space.step12)
                    .padding(.vertical, Tok.Space.step8)
                ScrollView {
                    VStack(alignment: .leading, spacing: Tok.Space.step16) {
                        switch app.detailTab {
                        case .master: MasterTab(item: item, allItems: allItems, isMain: app.datasetID == StashDataset.first.id)
                        case .stock: StockTab(item: item, allItems: allItems)
                        case .media: MediaTab(item: item)
                        case .parts: PartsTab(item: item, allItems: allItems, relations: relations)
                        case .history: HistoryTab(position: item.position)
                        }
                    }
                    .padding(.horizontal, Tok.Space.step12)
                    .padding(.bottom, Tok.Space.step16)
                }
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

    private var header: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step8) {
            HStack(alignment: .top, spacing: Tok.Space.step12) {
                ItemThumbnail(item: item, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                        .font(.alfaTitle).foregroundStyle(Tok.C.ink).lineLimit(2).textSelection(.enabled)
                    Text(StashText.join([item.sku, item.container])).font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: Tok.Space.step8) {
                FlowLayout {
                    statusMenu
                    VoltageBadge(volts: item.voltageV)
                    if item.condition == "defekt" { Badge(text: "defekt", style: .signal, symbol: "exclamationmark.triangle") }
                    if item.isBelowMinimum { Badge(text: "unter Minimum", style: .signal, symbol: "arrow.down.to.line") }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                basketMenu
                AlfaIconButton(symbol: app.isEditing ? "checkmark.circle.fill" : "pencil",
                               help: app.isEditing ? "Fertig (⌘E)" : "Bearbeiten (⌘E)") { toggleEdit() }
                    .keyboardShortcut("e")
                AlfaIconButton(symbol: "trash", help: item.status.allowsDelete ? "Löschen" : "Löschen nur aus Entwurf oder Archiv",
                               tint: item.status.allowsDelete ? Tok.C.signal : Tok.C.ink3) { confirmDelete = true }
                    .disabled(!item.status.allowsDelete)
            }
        }
        .padding(Tok.Space.step12)
        .overlay(alignment: .bottom) { Tok.C.line.frame(height: Tok.Size.hairline) }
    }

    private var statusMenu: some View {
        Menu {
            ForEach(ItemStatus.allCases) { status in
                Button {
                    ItemActions.setStatus(item, to: status, context: context, app: app)
                } label: {
                    Label(status.title, systemImage: item.status == status ? "checkmark" : status.symbol)
                }
            }
        } label: {
            Badge(text: item.status.title, style: item.status == .active ? .quiet : .inverse, symbol: item.status.symbol)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Status ändern")
    }

    private var basketMenu: some View {
        Menu {
            if baskets.isEmpty { Text("Noch kein Korb") }
            ForEach(baskets) { basket in
                Button(basket.name.isEmpty ? "Ohne Namen" : basket.name) {
                    BasketActions.add(item, to: basket, context: context)
                    app.notify("In „\(basket.name)“ gelegt")
                }
            }
        } label: {
            Image(systemName: "basket").font(.system(size: 13)).foregroundStyle(Tok.C.ink2).frame(width: Tok.Space.step28, height: Tok.Space.step28)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("In Korb legen")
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
        app.profile?.column(for: role).flatMap { origins[$0] }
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
                FlowLayout { ForEach(item.tagList, id: \.self) { Badge(text: $0) } }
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
