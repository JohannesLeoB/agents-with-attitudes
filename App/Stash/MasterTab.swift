import Chrome
import Core
import Design
import Stash
import SwiftUI

struct MasterTab: View {
    @Environment(\.appearance) private var appearance
    @Environment(StashState.self) private var app
    @Bindable var item: Item
    @State private var opened: Set<String> = []

    private static let folded: Set<String> = ["stash.fact.group.extra", "stash.fact.group.origin"]

    private var source: String? { app.link.map { Format.join([$0.kindTitle(appearance), $0.tableName]) } }

    private var shownSource: String {
        source ?? OriginEngine.decode(item.originJSON).map { appearance.say(OriginEngine.title($0.src)) } ?? ""
    }

    private func origin(_ role: SourceRole, in origins: [String: ValueOrigin]) -> ValueOrigin? {
        let taken = OriginEngine.takenOrigins(of: item)[role]
        if let taken, taken.locallyChanged == false { return taken }
        return app.profile?.column(for: role).flatMap { origins[$0] } ?? taken
    }

    var body: some View {
        let origins = OriginEngine.origins(of: item, mapping: app.profile, source: shownSource)
        ForEach(sections(origins)) { section in
            if Self.folded.contains(section.key) {
                FoldSection(text: appearance.text(section.key), detail: Text(verbatim: Format.number(section.lines.count)), open: opened.contains(section.key), inset: Raster.listInset,
                            toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { opened.formSymmetricDifference([section.key]) } }) {
                    ForEach(section.lines) { FieldLineRow(line: $0) }
                }
            } else {
                BlockHead(text: appearance.text(section.key))
                ForEach(section.lines) { FieldLineRow(line: $0) }
            }
        }
        if !item.tagList.isEmpty {
            BlockHead(text: appearance.text("stash.fact.group.tags"))
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                ForEach(item.tagList, id: \.self) { StageChip(label: Text(verbatim: $0)) }
            }
            .padding(.horizontal, Raster.markEdge)
        }
    }

    private func sections(_ origins: [String: ValueOrigin]) -> [FieldSection] {
        let unit: (Double?, Dimension) -> String = { value, unit in value.map { Format.measure($0, unit) } ?? "" }
        var sections = [
            FieldSection(key: "stash.fact.group.electrical", lines: [
                fact("stash.fact.voltage", unit(item.voltageV, UnitElectricPotentialDifference.volts), origin(.voltage, in: origins)),
                fact("stash.fact.current", unit(item.currentA, UnitElectricCurrent.amperes), origin(.current, in: origins)),
                fact("stash.fact.parameters", item.electricalParameters, origin(.electrical, in: origins)),
            ]),
            FieldSection(key: "stash.fact.group.measures", lines: [
                fact("stash.fact.shape", item.dimensionsNote, origin(.dimensions, in: origins)),
                fact("stash.fact.dimensions", dimensionText, nil),
                fact("stash.fact.pitch", unit(item.pitchMM, UnitLength.millimeters), origin(.pitch, in: origins)),
            ]),
            FieldSection(key: "stash.fact.group.identity", lines: [
                fact("stash.fact.sku", item.sku, nil),
                fact("stash.fact.category", Format.join([item.mainCategory, item.subcategory], separator: " \u{203A} "), origin(.group, in: origins)),
                fact("stash.fact.maker", item.manufacturer, origin(.maker, in: origins)),
                fact("stash.fact.model", item.modelType, origin(.model, in: origins)),
                fact("stash.fact.makerNumber", item.manufacturerNumber, origin(.makerNumber, in: origins)),
                fact("stash.fact.material", item.material, origin(.material, in: origins)),
                fact("stash.fact.color", item.color, origin(.color, in: origins)),
                fact("stash.fact.barcode", item.ean, origin(.barcode, in: origins)),
                fact("stash.fact.condition", item.condition, origin(.condition, in: origins)),
            ]),
            FieldSection(key: "stash.fact.group.extra", lines: item.extraFields.sorted { $0.key < $1.key }.map { key, value in
                line(Text(verbatim: key), id: key, value, origins[key])
            }),
        ]
        let stamp = OriginEngine.decode(item.originJSON)
        sections.append(FieldSection(key: "stash.fact.group.origin", lines: [
            fact("stash.fact.source", stamp.map { source ?? appearance.say(OriginEngine.title($0.src)) } ?? "", nil),
            fact("stash.fact.record", stamp?.rec ?? "", nil),
            fact("stash.fact.synced", stamp.flatMap { OriginEngine.date($0.at) }.map(SyncStatus.clock) ?? "", nil),
            fact("stash.fact.changed", changedText(origins), nil),
            fact("stash.fact.confidence", item.confidence, origin(.confidence, in: origins)),
            fact("stash.fact.photoSource", item.photoSource, origin(.photoSource, in: origins)),
        ]))
        return sections.map { FieldSection(key: $0.key, lines: $0.lines.filter { !DatasetShape.blank($0.value) }) }.filter { !$0.lines.isEmpty }
    }

    private func fact(_ key: String, _ value: String, _ origin: ValueOrigin?) -> FieldLine {
        line(appearance.text(key), id: key, value, origin)
    }

    private func line(_ label: Text, id: String, _ value: String, _ origin: ValueOrigin?) -> FieldLine {
        FieldLine(id: id, label: label, value: value, origin: origin.map { $0.phrases.map(appearance.say) }, changed: origin?.locallyChanged ?? false)
    }

    private func changedText(_ origins: [String: ValueOrigin]) -> String {
        let count = origins.values.filter(\.locallyChanged).count
        return count == 0 ? "" : appearance.count("stash.fact.changed.fields", count)
    }

    private var dimensionText: String {
        let parts: [(String, Double?)] = [("stash.fact.width", item.widthMM), ("stash.fact.height", item.heightMM),
                                          ("stash.fact.depth", item.depthMM), ("stash.fact.length", item.lengthMM)]
        return Format.join(parts.compactMap { part in part.1.map { appearance.string(part.0) + " " + Format.measure($0, UnitLength.millimeters) } })
    }
}
