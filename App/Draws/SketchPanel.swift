import Chrome
import Core
import Design
import Draws
import SwiftUI

struct SketchPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: SketchDesk
    @State private var lengthText = ""
    @State private var headingText = ""

    var body: some View {
        @Bindable var draws = draws
        let sketch = draws.sketch
        let setup = draws.setup.sketch
        VStack(alignment: .leading, spacing: 0) {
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
            if let id = draws.selectedStroke, let stroke = sketch.strokes.first(where: { $0.id == id }) {
                selection(stroke)
            }
            if !sketch.strokes.isEmpty {
                list(sketch)
            }
        }
    }

    private func step(_ value: Double, unit: String) -> Text {
        value == 0 ? appearance.text("draws.sketch.off") : Text(verbatim: appearance.format(unit, Format.number(Int(value))))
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

    @ViewBuilder
    private func list(_ sketch: Sketch) -> some View {
        let walls = sketch.strokes.filter { $0.kind == .line }
        BlockHead(key: "draws.sketch.list")
        ForEach(Array(sketch.strokes.enumerated()), id: \.element.id) { _, stroke in
            let number = (stroke.kind == .line ? walls : sketch.strokes.filter { $0.kind == .measure }).firstIndex { $0.id == stroke.id } ?? 0
            FieldRow(label: Text(verbatim: appearance.format(stroke.kind == .line ? "draws.sketch.wall.n" : "draws.sketch.dimension.n",
                                                             String(number + 1))),
                     sub: appearance.text(stroke.certainty.key)) {
                Text(verbatim: appearance.format("draws.sketch.length", Format.number(Int(stroke.length.rounded()))))
                    .designText(stroke.id == draws.selectedStroke ? \.ink : \.inkSecondary, Tokens.TextStyle.caption)
                    .monospacedDigit()
            }
            .contentShape(Rectangle())
            .onTapGesture { draws.selectedStroke = stroke.id }
        }
        if !walls.isEmpty {
            FieldRow(label: appearance.text("draws.sketch.walls.total"), line: false) {
                Text(verbatim: appearance.format("draws.sketch.length", Format.number(Int(walls.map(\.length).reduce(0, +).rounded()))))
                    .designText(\.ink, Tokens.TextStyle.caption)
                    .monospacedDigit()
            }
        }
    }
}
