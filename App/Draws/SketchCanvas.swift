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
    @State private var calibrating: (from: SketchPoint, to: SketchPoint)?
    @State private var lengthText = ""
    @State private var image: NSImage?
    @State private var size: CGSize = .zero
    @FocusState private var focused: Bool
    @FocusState private var lengthFocused: Bool

    var body: some View {
        let sketch = draws.sketch
        let shown = draws.shownSketchLayers
        DrawingSurface(frame: $surface) { frame in
            if draws.underlay, let image, let rect = underlayRect(image, sketch) {
                let corner = frame.view(rect.origin)
                Image(nsImage: image)
                    .resizable()
                    .frame(width: rect.width * frame.scale, height: rect.height * frame.scale)
                    .opacity(Tokens.Opacity.canvasUnderlay)
                    .position(x: corner.x + rect.width * frame.scale / 2, y: corner.y + rect.height * frame.scale / 2)
                    .allowsHitTesting(false)
            }
            Canvas { context, _ in
                for stroke in sketch.strokes where shown.contains(stroke.layer) {
                    draw(stroke, selected: stroke.id == selected, in: &context, frame: frame)
                }
                if shown.contains(EditorLayer.sketchWalls.id) {
                    for corner in SketchCorners.corners(sketch) where corner.walls.contains(where: { $0 == selected }) || abs(corner.degrees - 90) > 0.5 {
                        draw(corner, in: &context, frame: frame)
                    }
                }
                if let draft {
                    draw(SketchStroke(kind: draws.tool == .line ? .line : .measure, layer: "", from: draft.from, to: draft.to),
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
                numberField(stroke.from, stroke.to, label: "draws.field.length", frame: frame) { length in
                    draws.setLength(length, of: stroke.id)
                }
            }
            if let calibrating {
                numberField(calibrating.from, calibrating.to, label: "draws.sketch.calibrate", frame: frame) { real in
                    draws.calibrate(measured: calibrating.from.distance(to: calibrating.to), real: real)
                }
            }
            if let underlay = sketch.underlay, !underlay.calibrated {
                Text(verbatim: appearance.string("draws.sketch.underlay.uncalibrated"))
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .padding(CGFloat(Tokens.Spacing.step12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .allowsHitTesting(false)
            }
            if sketch.isEmpty, sketch.underlay == nil, draft == nil {
                Text(verbatim: appearance.string("draws.sketch.hint"))
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: CGFloat(Tokens.Size.hintMaxWidth))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            self.size = size
            guard !fitted, size.width > 0 else { return }
            fitted = true
            surface = surface.fitting(bounds(sketch), into: size, margin: Tokens.Spacing.step32)
        }
        .onChange(of: draws.underlayData, initial: true) { _, data in
            image = data.flatMap(NSImage.init(data:))
            place()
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
            guard draft != nil || selected != nil || calibrating != nil else { return .ignored }
            draft = nil
            selected = nil
            close()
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
        calibrating = nil
        editing = stroke.id
    }

    private func close() {
        editing = nil
        calibrating = nil
    }

    private func numberField(_ start: SketchPoint, _ end: SketchPoint, label: String, frame: SurfaceFrame,
                             submit: @escaping (Double) -> Void) -> some View {
        let from = frame.view(CGPoint(x: start.x, y: start.y))
        let to = frame.view(CGPoint(x: end.x, y: end.y))
        return InputField(text: $lengthText, placeholder: appearance.text(label), labelKey: label, focus: $lengthFocused)
            .monospacedDigit()
            .frame(width: CGFloat(Tokens.Size.inlineFieldMinWidth))
            .background(appearance.color(\.lane))
            .position(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            .onSubmit {
                if let value = Int(lengthText.filter(\.isNumber)), value > 0 { submit(Double(value)) }
                close()
                focused = true
            }
            .onExitCommand { close() }
            .onAppear { lengthFocused = true }
            .onChange(of: lengthFocused) { _, now in if !now { close() } }
    }

    private func underlayRect(_ image: NSImage, _ sketch: Sketch) -> CGRect? {
        guard let scale = sketch.underlay?.scale, image.size.width > 0 else { return nil }
        return CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
    }

    private func place() {
        guard let image, image.size.width > 0, draws.sketch.underlay?.scale == nil, size.width > 0 else { return }
        let margin = Tokens.Spacing.step32
        let scale = (size.width - margin * 2) / surface.scale / image.size.width
        draws.placeUnderlay(scale: scale)
        let rect = CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
        surface = surface.fitting(rect.union(bounds(draws.sketch)), into: size, margin: margin)
    }

    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                switch draws.tool {
                case .line, .measure, .calibrate:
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
                case .calibrate:
                    guard let draft, draft.from.distance(to: draft.to) * frame.scale >= Tokens.Size.dragStart else { return }
                    editing = nil
                    lengthText = String(Int(draft.from.distance(to: draft.to).rounded()))
                    calibrating = draft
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

    private func draw(_ corner: SketchCorner, in context: inout GraphicsContext, frame: SurfaceFrame) {
        guard corner.degrees < 179.5 else { return }
        let point = frame.view(CGPoint(x: corner.point.x, y: corner.point.y))
        let label = context.resolve(Text(verbatim: appearance.format("draws.sketch.angle", Format.number(Int(corner.degrees.rounded()))))
            .font(Font(Typeface.font(Tokens.TextStyle.caption) as CTFont))
            .foregroundStyle(appearance.color(\.inkTertiary)))
        let reach = CGFloat(Tokens.Spacing.step16)
        context.draw(label, at: CGPoint(x: point.x + corner.bisector.x * reach, y: point.y + corner.bisector.y * reach))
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
