import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct SketchPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: SketchDesk
    @State private var lengthText = ""
    @State private var headingText = ""
    @State private var countText = ""
    @State private var heightText = ""
    @State private var labelText = ""

    var body: some View {
        @Bindable var draws = draws
        let sketch = draws.sketch
        let setup = draws.setup.sketch
        VStack(alignment: .leading, spacing: 0) {
            if draws.tool == .symbol, !setup.symbols.isEmpty {
                library(setup)
            }
            BlockHead(key: "draws.sketch.snap")
            FieldRow(label: appearance.text("draws.sketch.snap.ends")) {
                ToggleSwitch(isOn: $draws.sketchSnap.endpoints, labelKey: "draws.sketch.snap.ends")
            }
            if !setup.angleSteps.isEmpty {
                FieldRow(label: appearance.text("draws.sketch.snap.angle")) {
                    SegmentedControl(options: setup.angleSteps.map { SegmentOption(id: $0, label: step($0, unit: "draws.sketch.angle")) },
                                     selection: $draws.sketchSnap.angleStep)
                        .fixedSize()
                }
            }
            if !setup.lengthSteps.isEmpty {
                FieldRow(label: appearance.text("draws.sketch.snap.length"), line: false) {
                    SegmentedControl(options: setup.lengthSteps.map { SegmentOption(id: $0, label: step($0, unit: "draws.sketch.number")) },
                                     selection: $draws.sketchSnap.lengthStep)
                        .fixedSize()
                }
            }
            BlockHead(key: "draws.sketch.view")
            FieldRow(label: appearance.text("draws.sketch.scale"), line: false) {
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    Text(verbatim: appearance.format("draws.sketch.scale.value", Format.number(Int((PlanEngine.pointsPerMillimetre / desk.surface.scale).rounded()))))
                        .designText(\.inkSecondary, Tokens.TextStyle.caption)
                        .monospacedDigit()
                    SymbolButton(help: appearance.string("draws.sketch.zoom.out"), glyph: .minus) { desk.zoom(by: 1 / Tokens.Scale.drawingButton) }
                    SymbolButton(help: appearance.string("draws.sketch.zoom.in"), glyph: .plus) { desk.zoom(by: Tokens.Scale.drawingButton) }
                    TextButton(label: appearance.text("draws.sketch.fit"), size: .compact) { desk.fit(SketchDesk.bounds(sketch, underlay: nil)) }
                }
            }
            if let id = draws.selection, let stroke = sketch.strokes.first(where: { $0.id == id }) {
                selection(stroke)
            } else if let id = draws.selection, let mark = sketch.marks.first(where: { $0.id == id }) {
                selection(mark, symbol: setup.symbol(mark.symbol))
            }
        }
    }

    private func step(_ value: Double, unit: String) -> Text {
        value == 0 ? appearance.text("draws.sketch.off") : Text(verbatim: appearance.format(unit, Format.number(Int(value))))
    }

    @ViewBuilder
    private func library(_ setup: SketchSetup) -> some View {
        let chosen = draws.symbol ?? setup.symbols.first?.id
        let columns = [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.symbolTileMinWidth)), spacing: CGFloat(Tokens.Spacing.step4))]
        BlockHead(key: "draws.sketch.symbols")
        ForEach(setup.groups, id: \.self) { group in
            if !group.isEmpty {
                Text(verbatim: group)
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .padding(.top, CGFloat(Tokens.Spacing.step8))
            }
            LazyVGrid(columns: columns, spacing: CGFloat(Tokens.Spacing.step4)) {
                ForEach(setup.symbols.filter { $0.group == group }) { symbol in
                    SymbolTile(path: IconPath(data: symbol.path), title: Text(verbatim: symbol.name), selected: symbol.id == chosen) {
                        draws.symbol = symbol.id
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func selection(_ mark: SketchMark, symbol: SketchSymbol?) -> some View {
        if let symbol {
            BlockHead(text: Text(verbatim: symbol.name))
            FieldRow(label: appearance.text("draws.sketch.mark.amount")) {
                ValueField(text: $countText, labelKey: "draws.sketch.mark.amount") {
                    if let count = Int(countText.filter(\.isNumber)), count > 0 { draws.editMark(mark.id) { $0.count = count } }
                }
                .monospacedDigit()
            }
            FieldRow(label: appearance.text("draws.sketch.mark.mounting")) {
                ValueField(text: $heightText, labelKey: "draws.sketch.mark.mounting") {
                    let digits = heightText.filter(\.isNumber)
                    draws.editMark(mark.id) { $0.height = Int(digits).map(Double.init) }
                }
                .monospacedDigit()
            }
        } else {
            BlockHead(key: "draws.sketch.pin")
        }
        FieldRow(label: appearance.text("draws.sketch.mark.label")) {
            ValueField(text: $labelText, labelKey: "draws.sketch.mark.label") {
                let text = labelText.trimmingCharacters(in: .whitespacesAndNewlines)
                draws.editMark(mark.id) { $0.label = text }
            }
        }
        FieldRow(label: Text(verbatim: ""), line: false) {
            TextButton(label: appearance.text("draws.sketch.remove"), kind: .signal, size: .compact) { draws.removeMark(mark.id) }
        }
        .onChange(of: mark, initial: true) { _, now in
            countText = Format.number(now.count)
            heightText = now.height.map { String(Int($0.rounded())) } ?? ""
            labelText = now.label
        }
    }

    @ViewBuilder
    private func selection(_ stroke: SketchStroke) -> some View {
        BlockHead(key: stroke.kind == .line ? "draws.sketch.wall" : "draws.sketch.dimension")
        FieldRow(label: appearance.text("draws.field.length")) {
            ValueField(text: $lengthText, labelKey: "draws.field.length") {
                if let length = Int(lengthText.filter(\.isNumber)), length > 0 { draws.setLength(Double(length), of: stroke.id) }
            }
            .monospacedDigit()
        }
        FieldRow(label: appearance.text("draws.sketch.direction")) {
            ValueField(text: $headingText, labelKey: "draws.sketch.direction") {
                if let degrees = Double(headingText.filter { $0.isNumber || $0 == "." || $0 == "," }.replacingOccurrences(of: ",", with: ".")) {
                    draws.setAngle(degrees, of: stroke.id)
                }
            }
            .monospacedDigit()
        }
        FieldRow(label: appearance.text("draws.sketch.origin")) {
            TextButton(label: appearance.text(stroke.certainty.key), size: .compact) { draws.cycleCertainty(of: stroke.id) }
        }
        FieldRow(label: Text(verbatim: ""), line: false) {
            TextButton(label: appearance.text("draws.sketch.remove"), kind: .signal, size: .compact) { draws.removeStroke(stroke.id) }
        }
        .onChange(of: stroke, initial: true) { _, now in
            lengthText = String(Int(now.length.rounded()))
            headingText = Format.number(Int(now.heading.rounded()))
        }
    }
}
