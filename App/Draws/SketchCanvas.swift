import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

struct SketchCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var surface = SurfaceFrame()
    @State private var fitted = false
    @State private var draft: (from: SketchPoint, to: SketchPoint)?
    @State private var grabbed: SurfaceFrame?
    @State private var selected: String?
    @State private var editing: String?
    @State private var lengthText = ""
    @FocusState private var focused: Bool
    @FocusState private var lengthFocused: Bool

    var body: some View {
        let sketch = draws.sketch
        let shown = draws.shownSketchLayers
        DrawingSurface(frame: $surface) { frame in
            Canvas { context, _ in
                for stroke in sketch.strokes where shown.contains(stroke.layer) {
                    draw(stroke, selected: stroke.id == selected, in: &context, frame: frame)
                }
                if let draft {
                    draw(SketchStroke(kind: draws.tool == .measure ? .measure : .line, layer: "", from: draft.from, to: draft.to),
                         selected: true, in: &context, frame: frame)
                }
            }
            .allowsHitTesting(false)
            Color.clear
                .contentShape(Rectangle())
                .gesture(pointer(frame))
                .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { value in
                    guard draws.tool == .select else { return }
                    let world = frame.world(value.location)
                    if let stroke = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
                                                        layers: draws.shownSketchLayers) {
                        edit(stroke)
                    }
                })
            if let editing, let stroke = sketch.strokes.first(where: { $0.id == editing }) {
                lengthField(stroke, frame: frame)
            }
            if sketch.isEmpty, draft == nil {
                Text(verbatim: appearance.string("draws.sketch.hint"))
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: CGFloat(Tokens.Size.hintMaxWidth))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            guard !fitted, size.width > 0 else { return }
            fitted = true
            surface = surface.fitting(bounds(sketch), into: size, margin: Tokens.Spacing.step32)
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.delete) {
            guard let selected else { return .ignored }
            draws.removeStroke(selected)
            self.selected = nil
            return .handled
        }
        .onKeyPress(.escape) {
            guard draft != nil || selected != nil else { return .ignored }
            draft = nil
            selected = nil
            return .handled
        }
        .onKeyPress(.return) {
            guard let selected, let stroke = draws.sketch.strokes.first(where: { $0.id == selected }) else { return .ignored }
            edit(stroke)
            return .handled
        }
    }

    private func edit(_ stroke: SketchStroke) {
        selected = stroke.id
        lengthText = String(Int(stroke.length.rounded()))
        editing = stroke.id
    }

    private func lengthField(_ stroke: SketchStroke, frame: SurfaceFrame) -> some View {
        let from = frame.view(CGPoint(x: stroke.from.x, y: stroke.from.y))
        let to = frame.view(CGPoint(x: stroke.to.x, y: stroke.to.y))
        return InputField(text: $lengthText, placeholder: nil, labelKey: "draws.field.length", focus: $lengthFocused)
            .monospacedDigit()
            .frame(width: CGFloat(Tokens.Size.inlineFieldMinWidth))
            .background(appearance.color(\.lane))
            .position(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            .onSubmit {
                if let length = Int(lengthText.filter(\.isNumber)) { draws.setLength(Double(length), of: stroke.id) }
                editing = nil
                focused = true
            }
            .onExitCommand { editing = nil }
            .onAppear { lengthFocused = true }
            .onChange(of: lengthFocused) { _, now in if !now { editing = nil } }
    }

    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                switch draws.tool {
                case .line, .measure:
                    let start = snapped(value.startLocation, from: nil, frame: frame)
                    draft = (start, snapped(value.location, from: start, frame: frame))
                default:
                    let base = grabbed ?? frame
                    grabbed = base
                    surface = base.moved(by: value.translation)
                }
            }
            .onEnded { value in
                defer {
                    draft = nil
                    grabbed = nil
                }
                switch draws.tool {
                case .line, .measure:
                    guard let draft, draft.from.distance(to: draft.to) * frame.scale >= Tokens.Size.dragStart else { return }
                    draws.addStroke(draws.tool == .measure ? .measure : .line, from: draft.from, to: draft.to)
                default:
                    guard hypot(value.translation.width, value.translation.height) < Tokens.Size.dragStart else { return }
                    let world = frame.world(value.location)
                    selected = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
                                                   layers: draws.shownSketchLayers)?.id
                }
            }
    }

    private func snapped(_ point: CGPoint, from start: SketchPoint?, frame: SurfaceFrame) -> SketchPoint {
        let world = frame.world(point)
        return SketchSnap.point(SketchPoint(x: world.x, y: world.y), from: start, ends: draws.sketch.ends,
                                reach: Tokens.Size.snapDistance / frame.scale, upright: NSEvent.modifierFlags.contains(.shift))
    }

    private func bounds(_ sketch: Sketch) -> CGRect {
        sketch.ends.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
    }

    private func draw(_ stroke: SketchStroke, selected: Bool, in context: inout GraphicsContext, frame: SurfaceFrame) {
        let from = frame.view(CGPoint(x: stroke.from.x, y: stroke.from.y))
        let to = frame.view(CGPoint(x: stroke.to.x, y: stroke.to.y))
        let tone = selected ? appearance.color(\.focus) : appearance.color(stroke.kind == .line ? \.ink : \.inkSecondary)
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        switch stroke.kind {
        case .line:
            context.stroke(path, with: .color(tone), style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.segmentStroke) * 2, lineCap: .round))
        case .measure:
            context.stroke(path, with: .color(tone), lineWidth: CGFloat(Tokens.Size.hairline))
            let length = max(hypot(to.x - from.x, to.y - from.y), 1)
            let tick = CGFloat(Tokens.Spacing.step4)
            let normal = CGPoint(x: -(to.y - from.y) / length * tick, y: (to.x - from.x) / length * tick)
            var ticks = Path()
            for end in [from, to] {
                ticks.move(to: CGPoint(x: end.x - normal.x, y: end.y - normal.y))
                ticks.addLine(to: CGPoint(x: end.x + normal.x, y: end.y + normal.y))
            }
            context.stroke(ticks, with: .color(tone), lineWidth: CGFloat(Tokens.Size.hairline))
        }
        if selected {
            let radius = CGFloat(Tokens.Spacing.step4)
            for end in [from, to] {
                let knob = Path(ellipseIn: CGRect(x: end.x - radius, y: end.y - radius, width: radius * 2, height: radius * 2))
                context.fill(knob, with: .color(appearance.color(\.lane)))
                context.stroke(knob, with: .color(appearance.color(\.ink)), lineWidth: CGFloat(Tokens.Size.hairline))
            }
        }
        let label = context.resolve(Text(verbatim: appearance.format("draws.sketch.length", Format.number(Int(stroke.length.rounded()))))
            .font(Font(Typeface.font(Tokens.TextStyle.caption) as CTFont))
            .foregroundStyle(tone))
        let size = label.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let span = max(hypot(to.x - from.x, to.y - from.y), 1)
        var normal = CGPoint(x: -(to.y - from.y) / span, y: (to.x - from.x) / span)
        if normal.y > 0 || (normal.y == 0 && normal.x > 0) { normal = CGPoint(x: -normal.x, y: -normal.y) }
        let gap = CGFloat(Tokens.Spacing.step8) + abs(normal.x) * size.width / 2 + abs(normal.y) * size.height / 2
        context.draw(label, at: CGPoint(x: (from.x + to.x) / 2 + normal.x * gap, y: (from.y + to.y) / 2 + normal.y * gap))
    }
}
