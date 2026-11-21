import Foundation

extension DrawsState {
    public var sketch: Sketch { current?.sketch ?? Sketch() }

    public var shownSketchLayers: Set<String> {
        Set(EditorLayer.layers(of: .draw).map(\.id).filter { !hidden.contains($0) })
    }

    public func addStroke(_ kind: SketchKind, from: SketchPoint, to: SketchPoint) {
        guard from != to else { return }
        let layer = EditorLayer.sketchLayer(for: kind)
        change { $0.sketch.strokes.append(SketchStroke(kind: kind, layer: layer.id, from: from, to: to)) }
    }

    public func setLength(_ length: Double, of id: String) {
        guard length > 0 else { return }
        change { variant in
            guard let index = variant.sketch.strokes.firstIndex(where: { $0.id == id }) else { return }
            variant.sketch = SketchEdit.stretched(variant.sketch, at: index, to: length)
        }
    }

    public func removeStroke(_ id: String) {
        change { $0.sketch.strokes.removeAll { $0.id == id } }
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
