import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct MasterTab: View {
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
