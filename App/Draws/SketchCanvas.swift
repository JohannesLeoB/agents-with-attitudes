import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct SketchCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @Bindable var desk: SurfaceDesk
    @State private var draft: (from: SketchPoint, to: SketchPoint)?
    @State private var chain: SketchPoint?
    @State private var origin: SketchPoint?
    @State private var hover: CGPoint?
    @State private var typed = ""
    @State private var grabbed: SurfaceFrame?
    @State private var editing: String?
    @State private var calibrating: (from: SketchPoint, to: SketchPoint)?
    @State private var lengthText = ""
    @State private var moving: String?
    @State private var naming: String?
    @State private var labelText = ""
    @State private var image: NSImage?
    @State private var ink: (points: [SketchPoint], widths: [Double]) = ([], [])
    @FocusState private var focused: Bool
    @FocusState private var lengthFocused: Bool
    @FocusState private var labelFocused: Bool

    private var drawing: Bool { [.line, .measure, .calibrate].contains(draws.tool) }
    private var placing: Bool { [.symbol, .text].contains(draws.tool) }
    private var setup: SketchSetup { draws.setup.sketch }
    private var chosen: SketchSymbol? { draws.symbol.flatMap(setup.symbol) ?? setup.symbols.first }

    var body: some View {
        let sketch = draws.sketch
        let shown = draws.shownSketchLayers
        DrawingSurface(frame: $desk.surface) { frame in
            if draws.underlay, let image, let rect = underlayRect(image, sketch) {
                Image(nsImage: image)
                    .resizable()
                    .frame(width: rect.width * frame.scale, height: rect.height * frame.scale)
                    .opacity(Tokens.Opacity.canvasUnderlay)
                    .rotationEffect(.radians(frame.angle))
                    .position(frame.view(CGPoint(x: rect.midX, y: rect.midY)))
                    .allowsHitTesting(false)
            }
            Canvas { context, _ in
                for line in sketch.inks where shown.contains(line.layer) {
                    draw(ink: line.points, widths: line.widths, in: &context, frame: frame)
                }
                if !ink.points.isEmpty {
                    draw(ink: ink.points, widths: ink.widths, in: &context, frame: frame)
                }
                for stroke in sketch.strokes where shown.contains(stroke.layer) {
                    draw(stroke, selected: stroke.id == draws.selection, in: &context, frame: frame)
                }
                if shown.contains(EditorLayer.sketchWalls.id) {
                    for corner in SketchCorners.corners(sketch)
                    where corner.walls.contains(where: { $0 == draws.selection }) || abs(corner.degrees - 90) > 0.5 {
                        draw(corner, in: &context, frame: frame)
                    }
                }
                for mark in sketch.marks where shown.contains(mark.layer) {
                    draw(mark, selected: mark.id == draws.selection, in: &context, frame: frame)
                }
                if placing, let hover, grabbed == nil {
                    let spot = spot(hover, for: draws.tool == .symbol ? chosen : nil, frame: frame)
                    draw(SketchMark(symbol: draws.tool == .symbol ? chosen?.id ?? "" : "", layer: "", at: spot.at, angle: spot.angle),
                         selected: true, in: &context, frame: frame)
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
                    if let mark = mark(at: value.location, frame: frame) {
                        name(mark)
                    } else if let stroke = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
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
                .overlay {
                    RightClickOverlay(local: { screen, point in menu(at: point, screen: screen, frame: frame) })
                }
            if let editing, let stroke = sketch.strokes.first(where: { $0.id == editing }) {
                numberField(stroke.from, stroke.to, label: "draws.field.length", frame: frame) { length in
                    draws.setLength(length, of: stroke.id)
                }
            }
            if let naming, let mark = sketch.marks.first(where: { $0.id == naming }) {
                labelField(mark, frame: frame)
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
                ContentPlaceholder(kind: .empty, text: appearance.text("draws.sketch.hint"))
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            desk.measure(size) { sketch.bounds(underlay: image.flatMap { underlayRect($0, sketch) }) }
        }
        .onChange(of: draws.underlayData, initial: true) { _, data in
            image = data.flatMap(NSImage.init(data:))
            place()
        }
        .onChange(of: draws.tool) { _, _ in finish() }
        .onChange(of: draws.sketch.bounds(underlay: nil), initial: true) { _, box in desk.content = box }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: .decimalDigits) { press in
            guard chain != nil, editing == nil, calibrating == nil, press.modifiers.isEmpty else { return .ignored }
            typed += press.characters
            return .handled
        }
        .onKeyPress(characters: .letters) { press in
            guard editing == nil, calibrating == nil, naming == nil, press.modifiers.isEmpty, let tool = Self.shortcuts[press.characters.lowercased()] else {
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
            guard draws.selection != nil else { return .ignored }
            draws.removeSelection()
            return .handled
        }
        .onKeyPress(.escape) {
            guard draft != nil || chain != nil || draws.selection != nil || calibrating != nil else { return .ignored }
            finish()
            draws.selection = nil
            close()
            return .handled
        }
        .onKeyPress(.return) {
            if chain != nil, !typed.isEmpty, let line = preview(desk.surface) {
                commit(line, certainty: .measured)
                return .handled
            }
            guard let selected = draws.selection else { return .ignored }
            if let mark = draws.sketch.marks.first(where: { $0.id == selected }) {
                name(mark)
            } else if let stroke = draws.sketch.strokes.first(where: { $0.id == selected }) {
                edit(stroke)
            } else {
                return .ignored
            }
            return .handled
        }
    }

    private static let shortcuts: [String: CanvasMode] = ["v": .select, "l": .line, "m": .measure, "s": .symbol, "t": .text, "k": .calibrate]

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
        draws.selection = stroke.id
        lengthText = String(Int(stroke.length.rounded()))
        calibrating = nil
        editing = stroke.id
    }

    private func close() {
        editing = nil
        calibrating = nil
        naming = nil
    }

    private func name(_ mark: SketchMark) {
        draws.selection = mark.id
        labelText = mark.label
        editing = nil
        calibrating = nil
        naming = mark.id
    }

    private func labelField(_ mark: SketchMark, frame: SurfaceFrame) -> some View {
        let point = frame.view(CGPoint(x: mark.at.x, y: mark.at.y))
        return InputField(text: $labelText, placeholder: appearance.text("draws.sketch.mark.label"), labelKey: "draws.sketch.mark.label",
                          focus: $labelFocused)
            .frame(width: CGFloat(Tokens.Size.inlineFieldMinWidth))
            .background(appearance.color(\.lane))
            .position(x: point.x, y: point.y - CGFloat(Tokens.Spacing.step24))
            .onSubmit {
                keep(labelText, on: mark.id)
                focused = true
            }
            .onExitCommand { close() }
            .onAppear { labelFocused = true }
            .onChange(of: labelFocused) { _, now in if !now, naming == mark.id { keep(labelText, on: mark.id) } }
    }

    private func keep(_ label: String, on id: String) {
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        draws.editMark(id) { $0.label = text }
        close()
    }

    private func mark(at point: CGPoint, frame: SurfaceFrame) -> SketchMark? {
        let world = frame.world(point)
        return draws.sketch.mark(near: SketchPoint(x: world.x, y: world.y), within: max(setup.symbolSize / 2, Tokens.Size.snapDistance / frame.scale),
                                 layers: draws.shownSketchLayers)
    }

    /// Every command of the object under the pointer; the inspector keeps only its properties.
    private func menu(at point: CGPoint, screen: NSPoint, frame: SurfaceFrame) {
        let world = frame.world(point)
        var entries: [MenuEntry] = []
        if let mark = mark(at: point, frame: frame) {
            draws.selection = mark.id
            entries = [.row(MenuItem(id: "mark.label", label: appearance.text("draws.menu.label")) { name(mark) })]
            if let height = mark.height {
                entries.append(.row(MenuItem(id: "mark.room", label: appearance.text("draws.menu.roomHeight")) { draws.takeRoom(.height, height) }))
            }
            if setup.symbol(mark.symbol)?.mount != .wall {
                entries.append(.row(MenuItem(id: "mark.turn", label: appearance.text("draws.menu.turn")) {
                    draws.editMark(mark.id) { $0.angle = ($0.angle + 90).truncatingRemainder(dividingBy: 360) }
                }))
            }
            entries += [.separator(id: "mark.end"),
                        .row(MenuItem(id: "mark.remove", label: appearance.text("draws.menu.remove")) { draws.removeMark(mark.id) })]
        } else if let stroke = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
                                                   layers: draws.shownSketchLayers) {
            draws.selection = stroke.id
            entries = [.row(MenuItem(id: "stroke.length", label: appearance.text("draws.menu.length")) { edit(stroke) }),
                       .row(MenuItem(id: "stroke.room", label: appearance.text("draws.menu.roomWidth")) { draws.takeRoom(.width, stroke.length) }),
                       .separator(id: "stroke.origin")]
            entries += SketchCertainty.allCases.map { certainty in
                .row(MenuItem(id: "stroke." + certainty.rawValue, label: appearance.text(certainty.key), checked: stroke.certainty == certainty) {
                    draws.setCertainty(certainty, of: stroke.id)
                })
            }
            entries += [.separator(id: "stroke.end"),
                        .row(MenuItem(id: "stroke.remove", label: appearance.text("draws.menu.remove")) { draws.removeStroke(stroke.id) })]
        }
        guard !entries.isEmpty else { return }
        _ = MenuPanel.shared.show(entries: entries, anchor: .point(screen), window: NSApp.keyWindow, appearance: appearance)
    }

    private func spot(_ point: CGPoint, for symbol: SketchSymbol?, frame: SurfaceFrame) -> (at: SketchPoint, angle: Double) {
        let world = frame.world(point)
        let raw = SketchPoint(x: world.x, y: world.y)
        guard symbol?.mount == .wall,
              let foot = SketchMount.onWall(raw, sketch: draws.sketch, reach: max(setup.symbolSize, Tokens.Size.snapDistance / frame.scale),
                                            layers: draws.shownSketchLayers) else { return (raw, 0) }
        return foot
    }

    private func place(_ point: CGPoint, frame: SurfaceFrame) {
        if draws.tool == .text {
            let id = draws.addMark(nil, at: spot(point, for: nil, frame: frame).at)
            if let mark = draws.sketch.marks.first(where: { $0.id == id }) { name(mark) }
        } else if let symbol = chosen {
            let spot = spot(point, for: symbol, frame: frame)
            draws.selection = draws.addMark(symbol, at: spot.at, angle: spot.angle)
        }
    }

    private func move(_ id: String, to point: CGPoint, frame: SurfaceFrame) {
        guard let mark = draws.sketch.marks.first(where: { $0.id == id }) else { return }
        let symbol = setup.symbol(mark.symbol)
        let spot = spot(point, for: symbol, frame: frame)
        draws.editMark(id, key: "sketch.mark.move") { moved in
            moved.at = spot.at
            if symbol?.mount == .wall { moved.angle = spot.angle }
        }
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
        desk.fit(draws.sketch.bounds(underlay: CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)))
    }

    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                let world = frame.world(value.location)
                let point = SketchPoint(x: world.x, y: world.y)
                if draws.tool == .pen {
                    if ink.points.last.map({ $0.distance(to: point) * frame.scale >= Tokens.Size.inkStep }) ?? true {
                        ink.points.append(point)
                        ink.widths.append(penWidth(frame))
                    }
                    return
                }
                if draws.tool == .eraser {
                    draws.eraseInk(at: point, within: Tokens.Size.snapDistance / frame.scale)
                    return
                }
                let moved = hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart
                guard moved else { return }
                if drawing, chain == nil {
                    let start = snapped(value.startLocation, from: nil, frame: frame)
                    draft = (start, snapped(value.location, from: start, frame: frame))
                } else if draws.tool == .select, moving != nil || (grabbed == nil && mark(at: value.startLocation, frame: frame) != nil) {
                    if moving == nil, let mark = mark(at: value.startLocation, frame: frame) {
                        moving = mark.id
                        draws.selection = mark.id
                    }
                    if let moving { move(moving, to: value.location, frame: frame) }
                } else if !drawing {
                    let base = grabbed ?? frame
                    grabbed = base
                    desk.surface = base.moved(by: value.translation)
                }
            }
            .onEnded { value in
                defer {
                    grabbed = nil
                    moving = nil
                }
                if draws.tool == .pen {
                    draws.addInk(points: ink.points, widths: ink.widths)
                    ink = ([], [])
                    return
                }
                if draws.tool == .eraser { return }
                let moved = hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart
                if drawing {
                    if moved, let line = draft {
                        draft = nil
                        if line.from.distance(to: line.to) * frame.scale >= Tokens.Size.dragStart { commit(line, certainty: .estimated) }
                        if draws.tool == .line { finish() }
                    } else if !moved {
                        click(value.location, frame: frame)
                    }
                } else if placing, !moved {
                    place(value.location, frame: frame)
                } else if !moved, let mark = mark(at: value.location, frame: frame) {
                    draws.selection = mark.id
                } else if !moved {
                    let world = frame.world(value.location)
                    draws.selection = draws.sketch.stroke(near: SketchPoint(x: world.x, y: world.y), within: Tokens.Size.snapDistance / frame.scale,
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

    private func draw(_ mark: SketchMark, selected: Bool, in context: inout GraphicsContext, frame: SurfaceFrame) {
        let point = frame.view(CGPoint(x: mark.at.x, y: mark.at.y))
        let symbol = setup.symbol(mark.symbol)
        let own = symbol?.color.flatMap(HexColor.parse).map { Color(red: $0.red, green: $0.green, blue: $0.blue) }
        let tone = selected ? appearance.color(\.focus) : own ?? appearance.color(\.ink)
        let box = Tokens.Size.iconBox
        let unit = CGFloat(setup.symbolSize * frame.scale / box)
        var reach = CGFloat(Tokens.Spacing.step4)
        var middle = point
        if let symbol {
            let anchor = CGPoint(x: box / 2, y: symbol.mount == .wall ? box : box / 2)
            var figure = context
            figure.translateBy(x: point.x, y: point.y)
            figure.rotate(by: .degrees(mark.angle) + .radians(frame.angle))
            figure.scaleBy(x: unit, y: unit)
            figure.translateBy(x: -anchor.x, y: -anchor.y)
            let outline = GlyphOutline(icon: IconPath(data: symbol.path)).path(in: CGRect(x: 0, y: 0, width: box, height: box))
            figure.stroke(outline, with: .color(tone),
                          style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.segmentStroke) / unit, lineCap: .round, lineJoin: .round))
            let turn = mark.angle * .pi / 180 + frame.angle
            let lift = (x: (box / 2 - anchor.x) * unit, y: (box / 2 - anchor.y) * unit)
            middle = CGPoint(x: point.x + lift.x * cos(turn) - lift.y * sin(turn), y: point.y + lift.x * sin(turn) + lift.y * cos(turn))
            reach += unit * box / 2
        } else {
            let radius = CGFloat(Tokens.Spacing.step4)
            context.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)), with: .color(tone))
            reach += radius
        }
        var parts: [String] = []
        if mark.count > 1 { parts.append(appearance.format("draws.sketch.mark.count", Format.number(mark.count))) }
        if let height = mark.height {
            parts.append(appearance.format("draws.sketch.mark.height", Format.amount(height / 1000, digits: 2, locale: Format.locale(of: .main))))
        }
        if !mark.label.isEmpty { parts.append(mark.label) }
        guard !parts.isEmpty else { return }
        let label = context.resolve(Text(verbatim: Format.join(parts))
            .font(Font(Typeface.font(Tokens.TextStyle.caption) as CTFont))
            .foregroundStyle(tone))
        let size = label.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let turn = mark.angle * .pi / 180 + frame.angle
        let away = symbol?.mount == .wall ? CGPoint(x: sin(turn), y: -cos(turn)) : CGPoint(x: 1, y: 0)
        let gap = reach + abs(away.x) * size.width / 2 + abs(away.y) * size.height / 2
        context.draw(label, at: CGPoint(x: middle.x + away.x * gap, y: middle.y + away.y * gap))
    }

    private func draw(_ corner: SketchCorner, in context: inout GraphicsContext, frame: SurfaceFrame) {
        guard corner.degrees < 179.5 else { return }
        let point = frame.view(CGPoint(x: corner.point.x, y: corner.point.y))
        let label = context.resolve(Text(verbatim: appearance.format("draws.sketch.angle", Format.number(Int(corner.degrees.rounded()))))
            .font(Font(Typeface.font(Tokens.TextStyle.caption) as CTFont))
            .foregroundStyle(appearance.color(\.inkTertiary)))
        let size = label.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let reach = CGFloat(Tokens.Spacing.step16) + max(size.width, size.height) / 2
        let toward = frame.turn(CGPoint(x: corner.bisector.x, y: corner.bisector.y))
        context.draw(label, at: CGPoint(x: point.x + toward.x * reach, y: point.y + toward.y * reach))
    }

    /// The pen's width here: on a tablet the pressure narrows it, with a mouse it stays as set; kept in world units.
    private func penWidth(_ frame: SurfaceFrame) -> Double {
        let event = NSApp.currentEvent
        let pressure = event?.subtype == .tabletPoint ? Double(event?.pressure ?? 1) : 1
        let floor = draws.setup.sketch.penPressureFloor
        return draws.penWidth * (floor + (1 - floor) * pressure) / frame.scale
    }

    /// A freehand line as short round-capped pieces, each as wide as the pen was there.
    private func draw(ink points: [SketchPoint], widths: [Double], in context: inout GraphicsContext, frame: SurfaceFrame) {
        let tone = DrawsIcon.tone(EditorLayer.sketchNew.tone, appearance)
        let shown = points.map { frame.view(CGPoint(x: $0.x, y: $0.y)) }
        guard shown.count > 1 else {
            if let dot = shown.first, let width = widths.first {
                let side = width * frame.scale
                context.fill(Path(ellipseIn: CGRect(x: dot.x - side / 2, y: dot.y - side / 2, width: side, height: side)), with: .color(tone))
            }
            return
        }
        let middle = { (a: CGPoint, b: CGPoint) in CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        for index in 1..<shown.count {
            var piece = Path()
            if index == 1 {
                piece.move(to: shown[0])
                piece.addLine(to: middle(shown[0], shown[1]))
            } else {
                piece.move(to: middle(shown[index - 2], shown[index - 1]))
                piece.addQuadCurve(to: middle(shown[index - 1], shown[index]), control: shown[index - 1])
            }
            if index == shown.count - 1 { piece.addLine(to: shown[index]) }
            let width = (widths[index - 1] + widths[index]) / 2 * frame.scale
            context.stroke(piece, with: .color(tone), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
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
