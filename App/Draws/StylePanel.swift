import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct StylePanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let style = SheetDrawing.current(draws) {
            SectionHead(text: appearance.text("draws.style.look"))
                .padding(.horizontal, Raster.listInset)
            slider("draws.style.azimuth", style.azimuth, DrawingStyle.azimuthRange, degrees(style.azimuth)) { $0.azimuth = $1 }
            slider("draws.style.elevation", style.elevation, DrawingStyle.elevationRange, degrees(style.elevation)) { $0.elevation = $1 }
            SectionHead(text: appearance.text("draws.style.faces"))
                .padding(.horizontal, Raster.listInset)
            ForEach(Array(Self.faceKeys.enumerated()), id: \.offset) { index, key in
                FieldRow(label: appearance.text(key)) {
                    tones(SheetDrawing.ladder.map { SheetDrawing.paper.colors[keyPath: $0] }, names: Self.toneKeys,
                          selected: style.faces.indices.contains(index) ? style.faces[index] : nil) { tone in
                        change { if $0.faces.indices.contains(index) { $0.faces[index] = tone } }
                    }
                }
            }
            SectionHead(text: appearance.text("draws.style.edges"))
                .padding(.horizontal, Raster.listInset)
            slider("draws.style.edge", style.edge, DrawingStyle.edgeRange, millimetres(style.edge)) { $0.edge = $1 }
            slider("draws.style.outline", style.outline, DrawingStyle.outlineRange, millimetres(style.outline)) { $0.outline = $1 }
            SectionHead(text: appearance.text("draws.style.shadow"))
                .padding(.horizontal, Raster.listInset)
            FieldRow(label: appearance.text("draws.style.shadow")) {
                ToggleSwitch(isOn: Binding(get: { style.shadow }, set: { on in change { $0.shadow = on } }), labelKey: "draws.style.shadow")
            }
            slider("draws.style.strength", style.strength, DrawingStyle.strengthRange,
                   appearance.format("draws.style.percent", Format.number(Int(style.strength.rounded()))), enabled: style.shadow) { $0.strength = $1 }
            SectionHead(text: appearance.text("draws.style.accent"))
                .padding(.horizontal, Raster.listInset)
            FieldRow(label: appearance.text("draws.style.accentPart")) {
                accentChoice(style)
            }
            FieldRow(label: appearance.text("draws.style.accentColor"), line: false) {
                tones(SheetDrawing.accents, names: Self.accentKeys, selected: style.accentColor) { tone in change { $0.accentColor = tone } }
            }
        }
    }

    static let faceKeys = ["draws.style.top", "draws.style.side", "draws.style.front"]
    static let toneKeys = ["draws.tone.sheet", "draws.tone.well", "draws.tone.line", "draws.tone.lineStrong", "draws.tone.handle"]
    static let accentKeys = ["draws.tone.signal", "draws.tone.apricot", "draws.tone.coral", "draws.tone.ink"]

    private func change(_ key: String? = nil, _ edit: (inout DrawingStyle) -> Void) {
        guard var style = SheetDrawing.current(draws) else { return }
        edit(&style)
        draws.restyle(style, key: key)
    }

    private func slider(_ key: String, _ value: Double, _ range: DrawingRange, _ shown: String, enabled: Bool = true,
                        set: @escaping (inout DrawingStyle, Double) -> Void) -> some View {
        SliderField(label: appearance.text(key), value: Text(verbatim: shown),
                    amount: Binding(get: { value }, set: { amount in change(key) { set(&$0, amount) } }),
                    range: range.bounds, step: range.step, enabled: enabled)
    }

    private func tones(_ values: [ColorValue], names: [String], selected: String?, choose: @escaping (String) -> Void) -> some View {
        let hexes = values.map(SheetDrawing.tone)
        return Swatches(colors: values.map { SheetDrawing.paper.paint($0) }, names: names.map { appearance.text($0) },
                        selected: selected.flatMap { hexes.firstIndex(of: $0) }) { index in choose(hexes[index]) }
    }

    private func accentChoice(_ style: DrawingStyle) -> some View {
        let fronts = draws.current.map { PlanEngine.fronts($0, setup: draws.setup, packs: draws.packs, library: draws.library()) } ?? []
        let chosen = fronts.first { $0.id == style.accent }
        let check = appearance.text(SettingsKeys.menuCheck)
        return ChoiceButton(label: Text(verbatim: chosen.map(name) ?? appearance.string("draws.style.accentNone")), entries: {
            [.row(MenuItem(id: "", label: appearance.text("draws.style.accentNone"), check: chosen == nil ? check : nil) {
                change { $0.accent = nil }
            })] + fronts.map { front in
                .row(MenuItem(id: front.id, label: Text(verbatim: name(front)), check: front.id == style.accent ? check : nil) {
                    change { $0.accent = front.id }
                })
            }
        })
    }

    private func name(_ front: DrawingFront) -> String {
        let zones = draws.zones
        let zone = zones.indices.contains(front.zone) ? DrawsText.zone(zones[front.zone], at: front.zone, appearance) : ""
        return appearance.format("draws.style.frontName", zone, Format.number(front.cabinet + 1), front.name)
    }

    private func degrees(_ value: Double) -> String {
        appearance.format("draws.style.degrees", Format.number(Int(value.rounded())))
    }

    private func millimetres(_ value: Double) -> String {
        appearance.format("draws.style.millimetres", value.formatted(.number.precision(.fractionLength(2)).locale(appearance.locale)))
    }
}
