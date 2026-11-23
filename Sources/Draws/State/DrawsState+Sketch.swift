import Foundation

extension DrawsState {
    public var sketch: Sketch { current?.sketch ?? Sketch() }

    public var shownSketchLayers: Set<String> {
        Set(EditorLayer.layers(of: .draw).map(\.id).filter { !hidden.contains($0) })
    }

    @discardableResult
    public func addStroke(_ kind: SketchKind, from: SketchPoint, to: SketchPoint, certainty: SketchCertainty = .estimated) -> String? {
        guard from != to else { return nil }
        let stroke = SketchStroke(kind: kind, layer: EditorLayer.sketchLayer(for: kind).id, from: from, to: to, certainty: certainty)
        change { $0.sketch.strokes.append(stroke) }
        return stroke.id
    }

    public func setAngle(_ degrees: Double, of id: String) {
        change { variant in
            guard let index = variant.sketch.strokes.firstIndex(where: { $0.id == id }) else { return }
            variant.sketch = SketchEdit.turned(variant.sketch, at: index, to: degrees)
        }
    }

    public func setCertainty(_ certainty: SketchCertainty, of id: String) {
        change { variant in
            guard let index = variant.sketch.strokes.firstIndex(where: { $0.id == id }) else { return }
            variant.sketch.strokes[index].certainty = certainty
        }
    }

    public func cycleCertainty(of id: String) {
        change { variant in
            guard let index = variant.sketch.strokes.firstIndex(where: { $0.id == id }) else { return }
            variant.sketch.strokes[index].certainty = variant.sketch.strokes[index].certainty.next
        }
    }

    public func setLength(_ length: Double, of id: String) {
        guard length > 0 else { return }
        change { variant in
            guard let index = variant.sketch.strokes.firstIndex(where: { $0.id == id }) else { return }
            variant.sketch = SketchEdit.stretched(variant.sketch, at: index, to: length)
            variant.sketch.strokes[index].certainty = .measured
        }
    }

    /// Keeps a freehand line on the layer for new work; a line of a single point is dropped.
    public func addInk(points: [SketchPoint], widths: [Double]) {
        guard points.count > 1, points.count == widths.count else { return }
        let ink = SketchInk(layer: EditorLayer.sketchNew.id, points: points, widths: widths)
        change(key: nil) { $0.sketch.inks.append(ink) }
    }

    /// Removes the freehand lines the eraser touches; each removal is its own undo step.
    public func eraseInk(at point: SketchPoint, within reach: Double) {
        let shown = shownSketchLayers
        let hit = sketch.inks.filter { shown.contains($0.layer) && $0.touches(point, within: reach) }.map(\.id)
        guard !hit.isEmpty else { return }
        change { $0.sketch.inks.removeAll { hit.contains($0.id) } }
    }

    public func removeStroke(_ id: String) {
        change { $0.sketch.strokes.removeAll { $0.id == id } }
        if selection == id { selection = nil }
    }

    @discardableResult
    public func addMark(_ symbol: SketchSymbol?, at point: SketchPoint, angle: Double = 0, label: String = "") -> String {
        let layer = symbol.map { EditorLayer.sketchLayer(named: $0.layer) } ?? EditorLayer.sketchNotes
        let mark = SketchMark(symbol: symbol?.id ?? "", layer: layer.id, at: point, angle: angle, height: symbol?.height, label: label)
        change { $0.sketch.marks.append(mark) }
        return mark.id
    }

    public func editMark(_ id: String, key: String? = nil, _ edit: (inout SketchMark) -> Void) {
        change(key: key.map { $0 + "." + id }) { variant in
            guard let index = variant.sketch.marks.firstIndex(where: { $0.id == id }) else { return }
            edit(&variant.sketch.marks[index])
        }
    }

    public func removeMark(_ id: String) {
        change { $0.sketch.marks.removeAll { $0.id == id } }
        if selection == id { selection = nil }
    }

    public func removeSelection() {
        guard let selection else { return }
        if sketch.marks.contains(where: { $0.id == selection }) { removeMark(selection) } else { removeStroke(selection) }
    }

    public func calibrate(measured: Double, real: Double) {
        change { $0.sketch = SketchEdit.calibrated($0.sketch, measured: measured, real: real) }
    }

    public func placeUnderlay(scale: Double) {
        change(key: "sketch.underlay.scale") { variant in
            guard variant.sketch.underlay != nil, variant.sketch.underlay?.scale == nil else { return }
            variant.sketch.underlay?.scale = scale
        }
    }

    public func removeUnderlay() {
        change { $0.sketch.underlay = nil }
    }
}
