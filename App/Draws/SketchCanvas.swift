import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

struct SketchCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @Bindable var desk: SketchDesk
    @State private var draft: (from: SketchPoint, to: SketchPoint)?
    @State private var chain: SketchPoint?
    @State private var origin: SketchPoint?
    @State private var hover: CGPoint?
    @State private var typed = ""
    @State private var grabbed: SurfaceFrame?
    @State private var editing: String?
    @State private var calibrating: (from: SketchPoint, to: SketchPoint)?
    @State private var lengthText = ""
    @State private var image: NSImage?
    @FocusState private var focused: Bool
    @FocusState private var lengthFocused: Bool

    private var drawing: Bool { [.line, .measure, .calibrate].contains(draws.tool) }

    var body: some View {
        let sketch = draws.sketch
        let shown = draws.shownSketchLayers
        DrawingSurface(frame: $desk.surface) { frame in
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
                    draw(stroke, selected: stroke.id == draws.selectedStroke, in: &context, frame: frame)
                }
                if shown.contains(EditorLayer.sketchWalls.id) {
                    for corner in SketchCorners.corners(sketch)
                    where corner.walls.contains(where: { $0 == draws.selectedStroke }) || abs(corner.degrees - 90) > 0.5 {
                        draw(corner, in: &context, frame: frame)
                    }
                }
                if let line = preview(frame) {
                    draw(SketchStroke(kind: draws.tool == .line ? .line : .measure, layer: "", from: line.from, to: line.to),
                         selected: true, in: &context, frame: frame)
                }
            }
            .allowsHitTesting(false)
            Color.clear
                .contentShape(Rectangle())
                .gesture(pointer(frame))
                .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { value in
                    if chain != nil { return finish() }
                    guard draws.tool == .select else { return }
                    let world = frame.world(value.location)
                    if let stroke = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
                                                        layers: draws.shownSketchLayers) {
                        edit(stroke)
                    }
                })
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): hover = point
                    case .ended: hover = nil
                    }
                }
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
            if sketch.isEmpty, sketch.underlay == nil, draft == nil, chain == nil {
                ContentPlaceholder(kind: .empty, text: appearance.text("draws.sketch.hint"), glyph: { EmptyView() }, action: { EmptyView() })
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            desk.size = size
            guard !desk.fitted, size.width > 0 else { return }
            desk.fitted = true
            desk.fit(SketchDesk.bounds(sketch, underlay: image.flatMap { underlayRect($0, sketch) }))
        }
        .onChange(of: draws.underlayData, initial: true) { _, data in
            image = data.flatMap(NSImage.init(data:))
            place()
        }
        .onChange(of: draws.tool) { _, _ in finish() }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: .decimalDigits) { press in
            guard chain != nil, editing == nil, calibrating == nil else { return .ignored }
            typed += press.characters
            return .handled
        }
        .onKeyPress(characters: .letters) { press in
            guard editing == nil, calibrating == nil, press.modifiers.isEmpty, let tool = Self.shortcuts[press.characters.lowercased()] else {
                return .ignored
            }
            draws.tool = tool
            return .handled
        }
        .onKeyPress(.delete) {
            if !typed.isEmpty {
                typed.removeLast()
                return .handled
            }
            guard let selected = draws.selectedStroke else { return .ignored }
            draws.removeStroke(selected)
            return .handled
        }
        .onKeyPress(.escape) {
            guard draft != nil || chain != nil || draws.selectedStroke != nil || calibrating != nil else { return .ignored }
            finish()
            draws.selectedStroke = nil
            close()
            return .handled
        }
        .onKeyPress(.return) {
            if chain != nil, !typed.isEmpty, let line = preview(desk.surface) {
                commit(line, certainty: .measured)
                return .handled
            }
            guard let selected = draws.selectedStroke, let stroke = draws.sketch.strokes.first(where: { $0.id == selected }) else { return .ignored }
            edit(stroke)
            return .handled
        }
    }

    private static let shortcuts: [String: CanvasMode] = ["v": .select, "l": .line, "m": .measure, "k": .calibrate]

    private func preview(_ frame: SurfaceFrame) -> (from: SketchPoint, to: SketchPoint)? {
        if let draft { return draft }
        guard let chain, let hover else { return nil }
        let aimed = snapped(hover, from: chain, frame: frame)
        guard let length = Double(typed), length > 0 else { return (chain, aimed) }
        let angle = atan2(aimed.y - chain.y, aimed.x - chain.x)
        return (chain, SketchSnap.toward(chain, angle: angle, length: length))
    }

    private func commit(_ line: (from: SketchPoint, to: SketchPoint), certainty: SketchCertainty) {
        typed = ""
        switch draws.tool {
        case .calibrate:
            finish()
            lengthText = String(Int(line.from.distance(to: line.to).rounded()))
            calibrating = line
        case .line:
            draws.addStroke(.line, from: line.from, to: line.to, certainty: certainty)
            if line.to == origin { finish() } else { chain = line.to }
        default:
            draws.addStroke(.measure, from: line.from, to: line.to, certainty: certainty)
            finish()
        }
    }

    private func finish() {
        chain = nil
        origin = nil
        typed = ""
        draft = nil
    }

    private func edit(_ stroke: SketchStroke) {
        draws.selectedStroke = stroke.id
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
        guard let image, image.size.width > 0, draws.sketch.underlay?.scale == nil, desk.size.width > 0 else { return }
        let scale = (desk.size.width - Tokens.Spacing.step32 * 2) / desk.surface.scale / image.size.width
        draws.placeUnderlay(scale: scale)
        desk.fit(SketchDesk.bounds(draws.sketch, underlay: CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)))
    }

    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                let moved = hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart
                guard moved else { return }
                if drawing, chain == nil {
                    let start = snapped(value.startLocation, from: nil, frame: frame)
                    draft = (start, snapped(value.location, from: start, frame: frame))
                } else if !drawing {
                    let base = grabbed ?? frame
                    grabbed = base
                    desk.surface = base.moved(by: value.translation)
                }
            }
            .onEnded { value in
                defer { grabbed = nil }
                let moved = hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart
                if drawing {
                    if moved, let line = draft {
                        draft = nil
                        if line.from.distance(to: line.to) * frame.scale >= Tokens.Size.dragStart { commit(line, certainty: .estimated) }
                        if draws.tool == .line { finish() }
                    } else if !moved {
                        click(value.location, frame: frame)
                    }
                } else if !moved {
                    let world = frame.world(value.location)
                    draws.selectedStroke = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
                                                               layers: draws.shownSketchLayers)?.id
                }
            }
    }

    private func click(_ point: CGPoint, frame: SurfaceFrame) {
        guard let chain else {
            let start = snapped(point, from: nil, frame: frame)
            self.chain = start
            origin = start
            return
        }
        guard let line = typed.isEmpty ? (chain, snapped(point, from: chain, frame: frame)) : preview(frame), line.from != line.to else { return }
        commit(line, certainty: typed.isEmpty ? .estimated : .measured)
    }

    private func snapped(_ point: CGPoint, from start: SketchPoint?, frame: SurfaceFrame) -> SketchPoint {
        let world = frame.world(point)
        return SketchSnap.point(SketchPoint(x: world.x, y: world.y), from: start, ends: draws.sketch.ends,
                                reach: Tokens.Size.snapDistance / frame.scale, snapping: draws.sketchSnap, catching: Tokens.Ratio.angleCatch,
                                upright: NSEvent.modifierFlags.contains(.shift))
    }

    private func draw(_ corner: SketchCorner, in context: inout GraphicsContext, frame: SurfaceFrame) {
        guard corner.degrees < 179.5 else { return }
        let point = frame.view(CGPoint(x: corner.point.x, y: corner.point.y))
        let label = context.resolve(Text(verbatim: appearance.format("draws.sketch.angle", Format.number(Int(corner.degrees.rounded()))))
            .font(Font(Typeface.font(Tokens.TextStyle.caption) as CTFont))
            .foregroundStyle(appearance.color(\.inkTertiary)))
        let size = label.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let reach = CGFloat(Tokens.Spacing.step16) + max(size.width, size.height) / 2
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
