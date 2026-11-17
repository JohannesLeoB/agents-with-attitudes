import AppKit
import Chrome
import Design
import Stash
import SwiftUI
import UniformTypeIdentifiers

struct ItemEditorView: View {
    @Bindable var item: Item
    var groups: [String] = []

    @Environment(AppState.self) private var app
    @State private var groupDraft = ""
    @FocusState private var groupFocused: Bool

    private static let conditions = ["neu", "gebraucht", "defekt", "unbekannt"]
    private static let confidences = ["hoch", "mittel", "niedrig"]
    private static let units = ["Stk", "Satz", "Pack", "m"]

    private func options(_ base: [String], current: String) -> [String] {
        base.contains(current) || current.isEmpty ? base : base + [current]
    }

    private func commitGroup() {
        let trimmed = groupDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed != item.mainCategory { item.mainCategory = trimmed }
        if trimmed != groupDraft { groupDraft = trimmed }
    }

    var body: some View {
        Form {
            Section("Allgemein") {
                LabeledContent("Position", value: "#\(item.position)")
                TextField("Artikelbezeichnung", text: $item.name)
                    .onChange(of: item.name) { _, new in
                        if new.count > StashText.maxNameLength { item.name = StashText.clip(new, to: StashText.maxNameLength) }
                    }
                TextField("Container", text: $item.container)
                if app.datasetID == StashDataset.first.id {
                    Picker("Hauptkategorie", selection: $item.mainCategory) {
                        ForEach(options(MainCategory.allCases.map(\.rawValue), current: item.mainCategory), id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                } else {
                    HStack {
                        TextField("Hauptkategorie", text: $groupDraft, prompt: Text("Gruppe wählen oder neu eintippen"))
                            .focused($groupFocused)
                            .onSubmit { commitGroup() }
                            .onChange(of: groupFocused) { _, focused in if !focused { commitGroup() } }
                            .onDisappear { commitGroup() }
                        Menu {
                            ForEach(options(groups, current: item.mainCategory), id: \.self) { name in
                                Button(name) { groupDraft = name; commitGroup() }
                            }
                        } label: { Image(systemName: "chevron.up.chevron.down") }
                            .menuStyle(.borderlessButton).fixedSize()
                            .disabled(groups.isEmpty)
                    }
                    .onAppear { groupDraft = item.mainCategory }
                    .onChange(of: item.mainCategory) { _, new in if !groupFocused { groupDraft = new } }
                }
                TextField("Unterkategorie", text: $item.subcategory)
                Picker("Zustand", selection: $item.condition) {
                    ForEach(options(Self.conditions, current: item.condition), id: \.self) { Text($0).tag($0) }
                }
                Picker("Konfidenz", selection: $item.confidence) {
                    ForEach(options(Self.confidences, current: item.confidence), id: \.self) { Text($0).tag($0) }
                }
            }

            Section {
                LabeledContent("Menge", value: "\(item.quantity)")
                Stepper("Mindestbestand: \(item.minQuantity)", value: $item.minQuantity, in: 0...100_000)
                Picker("Einheit", selection: $item.unit) {
                    ForEach(options(Self.units, current: item.unit), id: \.self) { Text($0).tag($0) }
                }
                Toggle("Menge gesichert (exakt gezählt)", isOn: Binding(
                    get: { item.isQuantityConfirmed },
                    set: { item.setQuantityConfirmed($0) }
                ))
                TextField("Menge gesichert – Text", text: $item.quantityConfirmed,
                          prompt: Text("Ja  oder  Nein (ca. 50–100 Stück)"))
            } header: {
                Text("Bestand")
            }

            Section {
                OptionalNumberField(title: "Spannung", unit: "V", value: $item.voltageV)
                OptionalNumberField(title: "Nennstrom", unit: "A", value: $item.currentA)
                TextField("Elektrische Parameter", text: $item.electricalParameters, axis: .vertical)
            } header: {
                Text("Elektrik")
            }

            Section("Maße") {
                TextField("Bauform / Maße", text: $item.dimensionsNote, axis: .vertical)
                OptionalNumberField(title: "Breite", unit: "mm", value: $item.widthMM)
                OptionalNumberField(title: "Höhe", unit: "mm", value: $item.heightMM)
                OptionalNumberField(title: "Tiefe", unit: "mm", value: $item.depthMM)
                OptionalNumberField(title: "Länge", unit: "mm", value: $item.lengthMM)
                OptionalNumberField(title: "Rastermaß", unit: "mm", value: $item.pitchMM)
            }

            Section("Identifikation") {
                TextField("Hersteller", text: $item.manufacturer)
                TextField("Typ / Modell", text: $item.modelType)
                TextField("Hersteller-Artikelnr.", text: $item.manufacturerNumber)
                TextField("EAN / Barcode", text: $item.ean)
                TextField("Tags (kommagetrennt, klein)", text: $item.tags)
                    .onChange(of: item.tags) { _, newValue in
                        if newValue != newValue.lowercased() { item.tags = newValue.lowercased() }
                    }
            }

            Section("Links") {
                TextField("Produktlink", text: $item.productLink)
                TextField("Datenblatt-Link", text: $item.datasheetLink)
                TextField("Nachbestell-Link", text: $item.referenceLink)
            }

            Section("Bild & Symbol") {
                HStack {
                    PictureMark(image: item.picture, path: item.glyph, side: Tokens.Size.pictureRow)
                    VStack(alignment: .leading) {
                        Button("Bild wählen …") { chooseImage() }
                        Button("Bild entfernen") { item.imageFile = "" }
                            .disabled(item.imageFile.isEmpty)
                    }
                    Spacer()
                }
                LabeledContent("Bilddatei", value: item.imageFile.isEmpty ? "–" : item.imageFile)
                TextField("SF-Symbol (Fallback)", text: $item.sfSymbol)
                TextField("Quellfoto", text: $item.photoSource)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .font(.face(Tokens.TextSize.body))
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.title = "Bauteilbild wählen"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let ext = url.pathExtension.isEmpty ? "png" : url.pathExtension.lowercased()
        let name = "pos_\(item.position)_custom_\(Int(Date().timeIntervalSince1970)).\(ext)"
        if let stored = try? ImageStore.importImage(from: url, preferredName: name) {
            item.imageFile = stored
        }
    }
}
