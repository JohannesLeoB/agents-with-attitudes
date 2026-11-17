import Chrome
import Design
import Shell
import Stash
import SwiftUI

struct MasterTab: View {
    @Environment(\.appearance) private var appearance
    @Environment(AppState.self) private var app
    @Bindable var item: Item

    private var source: String? { app.link.map { StashText.join([$0.kindTitle, $0.tableName]) } }

    private func origin(_ role: SourceRole, in origins: [String: ValueOrigin]) -> ValueOrigin? {
        let taken = OriginEngine.takenOrigins(of: item)[role]
        if let taken, taken.locallyChanged == false { return taken }
        return app.profile?.column(for: role).flatMap { origins[$0] } ?? taken
    }

    var body: some View {
        let origins = OriginEngine.origins(of: item, mapping: app.profile, source: source)
        ForEach(groups(origins)) { group in
            SectionHead(text: appearance.text(group.key))
                .padding(.horizontal, Raster.listInset)
            ForEach(group.facts) { fact in
                FieldRow(label: fact.label) {
                    Text(verbatim: fact.value)
                        .designText(\.inkSecondary, size: Tokens.TextSize.body)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                    if let origin = fact.origin {
                        CertaintyDot(level: origin.locallyChanged ? .likely : .sure, label: Text(verbatim: origin.text))
                    }
                }
            }
        }
        if !item.tagList.isEmpty {
            SectionHead(text: appearance.text("stash.fact.group.tags"))
                .padding(.horizontal, Raster.listInset)
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                ForEach(item.tagList, id: \.self) { StageChip(label: Text(verbatim: $0)) }
            }
            .padding(.horizontal, Raster.markEdge)
        }
    }

    private func groups(_ origins: [String: ValueOrigin]) -> [FactGroup] {
        let unit: (Double?, String) -> String = { value, unit in value.map { NumberText.format($0) + " " + unit } ?? "" }
        var groups = [
            FactGroup(key: "stash.fact.group.electrical", facts: [
                fact("stash.fact.voltage", unit(item.voltageV, "V"), origin(.voltage, in: origins)),
                fact("stash.fact.current", unit(item.currentA, "A"), origin(.current, in: origins)),
                fact("stash.fact.parameters", item.electricalParameters, origin(.electrical, in: origins)),
            ]),
            FactGroup(key: "stash.fact.group.measures", facts: [
                fact("stash.fact.shape", item.dimensionsNote, origin(.dimensions, in: origins)),
                fact("stash.fact.dimensions", dimensionText, nil),
                fact("stash.fact.pitch", unit(item.pitchMM, "mm"), origin(.pitch, in: origins)),
            ]),
            FactGroup(key: "stash.fact.group.identity", facts: [
                fact("stash.fact.sku", item.sku, nil),
                fact("stash.fact.category", StashText.join([item.mainCategory, item.subcategory], separator: " \u{203A} "), origin(.group, in: origins)),
                fact("stash.fact.maker", item.manufacturer, origin(.maker, in: origins)),
                fact("stash.fact.model", item.modelType, origin(.model, in: origins)),
                fact("stash.fact.makerNumber", item.manufacturerNumber, origin(.makerNumber, in: origins)),
                fact("stash.fact.barcode", item.ean, origin(.barcode, in: origins)),
                fact("stash.fact.condition", item.condition, origin(.condition, in: origins)),
                fact("stash.fact.confidence", item.confidence, origin(.confidence, in: origins)),
                fact("stash.fact.photoSource", item.photoSource, origin(.photoSource, in: origins)),
            ]),
            FactGroup(key: "stash.fact.group.extra", facts: item.extraFields.sorted { $0.key < $1.key }.map { key, value in
                Fact(id: key, label: Text(verbatim: key), value: value, origin: origins[key])
            }),
        ]
        if let stamp = OriginEngine.decode(item.originJSON) {
            groups.append(FactGroup(key: "stash.fact.group.origin", facts: [
                fact("stash.fact.source", source ?? OriginEngine.title(stamp.src), nil),
                fact("stash.fact.record", stamp.rec ?? "", nil),
                fact("stash.fact.synced", OriginEngine.date(stamp.at).map(SyncStatus.clock) ?? "", nil),
                fact("stash.fact.changed", changedText(origins), nil),
            ]))
        }
        return groups.map { FactGroup(key: $0.key, facts: $0.facts.filter { !DatasetShape.blank($0.value) }) }.filter { !$0.facts.isEmpty }
    }

    private func fact(_ key: String, _ value: String, _ origin: ValueOrigin?) -> Fact {
        Fact(id: key, label: appearance.text(key), value: value, origin: origin)
    }

    private func changedText(_ origins: [String: ValueOrigin]) -> String {
        let count = origins.values.filter(\.locallyChanged).count
        return count == 0 ? "" : appearance.count("stash.fact.changed.fields", count)
    }

    private var dimensionText: String {
        let parts: [(String, Double?)] = [("stash.fact.width", item.widthMM), ("stash.fact.height", item.heightMM),
                                          ("stash.fact.depth", item.depthMM), ("stash.fact.length", item.lengthMM)]
        return parts.compactMap { part in part.1.map { appearance.string(part.0) + " " + NumberText.format($0) + " mm" } }
            .joined(separator: " \u{00B7} ")
    }
}
