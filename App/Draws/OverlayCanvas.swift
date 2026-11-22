import AppKit
import Chrome
import Core
import Design
import Draws
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// One page of a drawing, rendered once at a resolution that holds up when zoomed in.
struct OverlaySheet {
    let image: NSImage
    let size: CGSize

    static func load(_ url: URL, page: Int) -> OverlaySheet? {
        if let document = PDFDocument(url: url), document.pageCount > 0, let shown = document.page(at: min(max(page, 0), document.pageCount - 1)) {
            let bounds = shown.bounds(for: .cropBox)
            let size = shown.rotation % 180 == 0 ? bounds.size : CGSize(width: bounds.height, height: bounds.width)
            let render = Tokens.Scale.overlayRender
            return OverlaySheet(image: shown.thumbnail(of: CGSize(width: size.width * render, height: size.height * render), for: .cropBox), size: size)
        }
        guard let image = NSImage(contentsOf: url) else { return nil }
        return OverlaySheet(image: image, size: image.size)
    }

    static let types: [UTType] = [.pdf, .image]

    /// The date a drawing stands for: from a name that starts with JJJJMMTT, else when the file last changed.
    static func date(_ url: URL) -> Date? {
        let digits = url.lastPathComponent.prefix(8)
        if digits.count == 8, digits.allSatisfy(\.isNumber), let year = Int(digits.prefix(4)), let month = Int(digits.dropFirst(4).prefix(2)),
           let day = Int(digits.suffix(2)), let date = Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) {
            return date
        }
        return (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    /// Asks for two drawings and lays them on each other.
    @MainActor
    static func choose(_ draws: DrawsState, _ appearance: Appearance) {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = types
        panel.message = appearance.string("draws.overlay.choose")
        panel.directoryURL = draws.projectFolder ?? draws.templatesFolder()
        guard panel.runModal() == .OK, let pair = SheetOverlay.pair(panel.urls) else { return }
        draws.overlay = pair
    }
}

/// How the newer drawing lies on the older one, in points of the older page.
struct OverlayLaying {
    let middle: CGPoint
    let scale: Double
    let angle: Double
    let shift: CGPoint

    init(_ overlay: SheetOverlay, newer: CGSize) {
        middle = CGPoint(x: newer.width / 2, y: newer.height / 2)
        scale = overlay.scale
        angle = overlay.degrees * .pi / 180
        shift = CGPoint(x: overlay.shiftX, y: overlay.shiftY)
    }

    func place(_ point: CGPoint) -> CGPoint {
        let u = (point.x - middle.x) * scale, v = (point.y - middle.y) * scale
        return CGPoint(x: middle.x + u * cos(angle) - v * sin(angle) + shift.x, y: middle.y + u * sin(angle) + v * cos(angle) + shift.y)
    }

    func box(_ size: CGSize) -> CGRect {
        let corners = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)].map(place)
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: xs.min() ?? 0, y: ys.min() ?? 0, width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
    }

    /// Adds a turn and scale about a point, then moves that point to its target: the second step of laying by points.
    func composed(_ overlay: inout SheetOverlay, factor: Double, turn: Double, from: CGPoint, to: CGPoint) {
        let base = CGPoint(x: middle.x + shift.x - from.x, y: middle.y + shift.y - from.y)
        let moved = CGPoint(x: to.x + factor * (base.x * cos(turn) - base.y * sin(turn)) - middle.x,
                            y: to.y + factor * (base.x * sin(turn) + base.y * cos(turn)) - middle.y)
        overlay.scale = scale * factor
        overlay.degrees = (angle + turn) * 180 / .pi
        overlay.shiftX = moved.x
        overlay.shiftY = moved.y
    }
}

/// The light table: the older drawing in one ink, the newer in another; where both agree the lines print dark.
/// The comparison lays the drawings roughly on each other; dragging, arrow keys or two clicked points lay them exactly.
struct OverlayCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let overlay: SheetOverlay
    @Bindable var desk: SurfaceDesk
    @State private var older: OverlaySheet?
    @State private var newer: OverlaySheet?
    @State private var held: CGPoint?
    @State private var drawing = false
    @State private var picks: [CGPoint] = []
    @State private var pointed = false
    @FocusState private var focused: Bool

    private var laying: OverlayLaying { OverlayLaying(overlay, newer: newer?.size ?? .zero) }

    private var box: CGRect {
        let below = CGRect(origin: .zero, size: older?.size ?? .zero)
        guard let newer else { return below }
        return below.union(laying.box(newer.size))
    }

    private var points: Double { overlay.comparison?.setup.pointsPerPixel ?? draws.setup.compare.pointsPerPixel }

    var body: some View {
        DrawingSurface(frame: $desk.surface) { frame in
            if let older, let newer {
                paper(older, newer, frame: frame)
                labels(frame)
                if !draws.isHidden(.compareFindings) { marks(frame) }
                if overlay.look == .curtain { grip(frame) }
                pickMarks(frame)
            } else if overlay.unreadable {
                ContentPlaceholder(kind: .empty, text: appearance.text("draws.overlay.unreadable"), glyph: { EmptyView() }, action: { EmptyView() })
                    .allowsHitTesting(false)
            }
            if overlay.picking {
                Text(verbatim: appearance.string(picks.count % 2 == 0 ? (picks.isEmpty ? "draws.overlay.pick.older" : "draws.overlay.pick.second")
                                                                 : "draws.overlay.pick.newer"))
                    .designText(\.inkSecondary, Tokens.TextStyle.caption)
                    .padding(CGFloat(Tokens.Spacing.step12))
                    .allowsHitTesting(false)
            }
            Color.clear
                .contentShape(Rectangle())
                .gesture(pointer(frame))
                .overlay {
                    RightClickOverlay(local: { screen, _ in
                        _ = MenuPanel.shared.show(entries: OverlayMenu.entries(draws, appearance), anchor: .point(screen), window: NSApp.keyWindow,
                                                  appearance: appearance)
                    })
                }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { desk.size = $0 }
        .onChange(of: box, initial: true) { _, box in desk.content = box }
        .task(id: [overlay.older.path, overlay.newer.path, String(overlay.olderPage), String(overlay.newerPage)]) {
            let fresh = older == nil || newer == nil
            older = OverlaySheet.load(overlay.older, page: overlay.olderPage)
            newer = OverlaySheet.load(overlay.newer, page: overlay.newerPage)
            draws.overlay?.unreadable = older == nil || newer == nil
            if fresh || !desk.fitted {
                desk.fitted = true
                desk.fit(box)
            }
        }
        .task(id: [overlay.older.path, overlay.newer.path]) { await compare() }
        .onChange(of: overlay.picking) { _, _ in picks = [] }
        .onChange(of: overlay.finding) { _, number in
            guard !pointed else { return pointed = false }
            guard let found = overlay.shownFindings.first(where: { $0.number == number }) else { return }
            desk.focus(found.rect(pointsPerPixel: points))
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: CharacterSet(charactersIn: "+=-01")) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "0": desk.fit(box)
            case "1": desk.actual(box)
            case "-": desk.zoom(by: 1 / Tokens.Scale.drawingButton)
            default: desk.zoom(by: Tokens.Scale.drawingButton)
            }
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "np")) { press in
            guard press.modifiers.isEmpty else { return .ignored }
            if press.characters == "p" {
                draws.overlay?.picking.toggle()
            } else if let next = overlay.nextFinding {
                draws.overlay?.finding = next.number
            }
            return .handled
        }
        .onKeyPress(.leftArrow, phases: .down) { nudge($0, dx: -1, dy: 0) }
        .onKeyPress(.rightArrow, phases: .down) { nudge($0, dx: 1, dy: 0) }
        .onKeyPress(.upArrow, phases: .down) { nudge($0, dx: 0, dy: -1) }
        .onKeyPress(.downArrow, phases: .down) { nudge($0, dx: 0, dy: 1) }
        .onKeyPress(.escape) {
            if overlay.picking {
                draws.overlay?.picking = false
            } else {
                draws.overlay = nil
            }
            return .handled
        }
    }

    // MARK: Drawing

    private func paper(_ older: OverlaySheet, _ newer: OverlaySheet, frame: SurfaceFrame) -> some View {
        let box = self.box
        let scale = frame.scale
        let corner = frame.view(box.origin)
        let laying = self.laying
        let width = box.width * scale, height = box.height * scale
        let curtain = overlay.look == .curtain
        let edge = width * overlay.curtain
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(SheetDrawing.paper.color(\.sheet))
            if !draws.isHidden(.compareOlder) {
                ZStack(alignment: .topLeading) {
                    inked(older, SheetDrawing.paper.colors.sheetOlder, scale: scale)
                        .offset(x: -box.minX * scale, y: -box.minY * scale)
                }
                .frame(width: width, height: height, alignment: .topLeading)
                .mask(alignment: .topLeading) { Rectangle().frame(width: curtain ? edge : width, height: height) }
            }
            if !draws.isHidden(.compareNewer) {
                ZStack(alignment: .topLeading) {
                    inked(newer, SheetDrawing.paper.colors.sheetNewer, scale: scale)
                        .scaleEffect(laying.scale)
                        .rotationEffect(.radians(laying.angle))
                        .offset(x: (laying.shift.x - box.minX) * scale, y: (laying.shift.y - box.minY) * scale)
                }
                .frame(width: width, height: height, alignment: .topLeading)
                .mask(alignment: .topLeading) { Rectangle().frame(width: curtain ? width - edge : width, height: height).offset(x: curtain ? edge : 0) }
                .blendMode(curtain ? .normal : .multiply)
            }
            if curtain {
                Rectangle()
                    .fill(appearance.color(\.focus))
                    .frame(width: CGFloat(Tokens.Size.segmentStroke), height: height)
                    .offset(x: edge - CGFloat(Tokens.Size.segmentStroke) / 2)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
        .compositingGroup()
        .shadowLayers(\.dragImage, shown: true)
        .rotationEffect(.radians(frame.angle), anchor: .topLeading)
        .offset(x: corner.x, y: corner.y)
        .allowsHitTesting(false)
    }

    /// The grip in the middle of the curtain's edge.
    private func grip(_ frame: SurfaceFrame) -> some View {
        let box = self.box
        let spot = frame.view(CGPoint(x: box.minX + box.width * overlay.curtain, y: box.midY))
        let side = CGFloat(Tokens.Size.symbolSize)
        return Glyph(.swap)
            .foregroundStyle(appearance.color(\.ink))
            .frame(width: side, height: side)
            .background(Circle().fill(appearance.color(\.lane)))
            .overlay(Circle().strokeBorder(appearance.color(\.lineStrong), lineWidth: CGFloat(Tokens.Size.hairline)))
            .position(spot)
            .allowsHitTesting(false)
    }

    /// Name and date of each state under its corner of the sheet: older left, newer right.
    @ViewBuilder
    private func labels(_ frame: SurfaceFrame) -> some View {
        let box = self.box
        let gap = CGFloat(Tokens.Spacing.step4) / frame.scale
        let left = frame.view(CGPoint(x: box.minX, y: box.maxY + gap))
        let right = frame.view(CGPoint(x: box.maxX, y: box.maxY + gap))
        let half = box.width * frame.scale / 2
        stamp(overlay.older, layer: .compareOlder)
            .frame(width: half, alignment: .leading)
            .rotationEffect(.radians(frame.angle), anchor: .topLeading)
            .offset(x: left.x, y: left.y)
            .allowsHitTesting(false)
        stamp(overlay.newer, layer: .compareNewer)
            .frame(width: half, alignment: .trailing)
            .rotationEffect(.radians(frame.angle), anchor: .topTrailing)
            .offset(x: right.x - half, y: right.y)
            .allowsHitTesting(false)
    }

    private func stamp(_ url: URL, layer: EditorLayer) -> some View {
        let date = OverlaySheet.date(url).map { $0.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(Format.locale(of: .main))) }
        let swatch = Text(verbatim: "●").foregroundStyle(DrawsIcon.tone(layer.tone, appearance))
        let name = Text(verbatim: Format.join([url.deletingPathExtension().lastPathComponent, date ?? ""], separator: " · "))
        return Text("\(swatch) \(name)")
            .designText(\.inkSecondary, Tokens.TextStyle.caption)
            .lineLimit(1)
    }

    /// A black-on-white drawing printed in one ink: white stays paper, black takes the ink.
    private func inked(_ sheet: OverlaySheet, _ ink: ColorValue, scale: Double) -> some View {
        Image(nsImage: sheet.image)
            .resizable()
            .interpolation(.high)
            .colorInvert()
            .colorMultiply(Color(red: 1 - ink.red, green: 1 - ink.green, blue: 1 - ink.blue))
            .colorInvert()
            .frame(width: sheet.size.width * scale, height: sheet.size.height * scale)
    }

    static func ink(_ change: PlanChange) -> Color {
        let colors = SheetDrawing.paper.colors
        let value = switch change {
        case .added: colors.sheetNewer
        case .removed: colors.sheetOlder
        case .changed: colors.sheetInk
        }
        return Color(red: value.red, green: value.green, blue: value.blue)
    }

    /// Numbered frames around the findings; the chosen one stronger.
    private func marks(_ frame: SurfaceFrame) -> some View {
        ForEach(overlay.shownFindings) { found in
            let rect = found.rect(pointsPerPixel: points)
            let corner = frame.view(rect.origin)
            let chosen = found.number == overlay.finding
            let ink = Self.ink(found.change)
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .strokeBorder(ink, lineWidth: CGFloat(chosen ? Tokens.Size.segmentStroke * 2 : Tokens.Size.hairline * 2))
                    .frame(width: rect.width * frame.scale, height: rect.height * frame.scale)
                Text(verbatim: String(found.number))
                    .designText(\.onInverse, Tokens.TextStyle.caption)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                    .background(Capsule().fill(ink))
                    .offset(y: -CGFloat(Tokens.Spacing.step16))
            }
            .rotationEffect(.radians(frame.angle), anchor: .topLeading)
            .offset(x: corner.x, y: corner.y)
            .allowsHitTesting(false)
        }
    }

    /// Crosses on the clicked points: older ink for points in the older drawing, newer ink for the newer.
    private func pickMarks(_ frame: SurfaceFrame) -> some View {
        let reach = CGFloat(Tokens.Spacing.step8)
        return ForEach(Array(picks.enumerated()), id: \.offset) { index, point in
            let spot = frame.view(point)
            let colors = SheetDrawing.paper.colors
            let value = index % 2 == 0 ? colors.sheetOlder : colors.sheetNewer
            Path { path in
                path.move(to: CGPoint(x: spot.x - reach, y: spot.y))
                path.addLine(to: CGPoint(x: spot.x + reach, y: spot.y))
                path.move(to: CGPoint(x: spot.x, y: spot.y - reach))
                path.addLine(to: CGPoint(x: spot.x, y: spot.y + reach))
            }
            .stroke(Color(red: value.red, green: value.green, blue: value.blue), lineWidth: CGFloat(Tokens.Size.segmentStroke))
            .allowsHitTesting(false)
        }
    }

    // MARK: Working

    private func compare() async {
        guard overlay.comparison == nil else { return }
        draws.overlay?.comparing = true
        let older = overlay.older, newer = overlay.newer, setup = draws.setup.compare
        let result = await Task.detached(priority: .userInitiated) { try? PlanCompare.run(older: older, newer: newer, setup: setup) }.value
        guard draws.overlay?.older == older, draws.overlay?.newer == newer else { return }
        if let result {
            draws.overlay?.take(result)
        } else {
            draws.overlay?.comparing = false
        }
    }

    /// Drag moves the newer drawing and snaps to where the comparison laid it; a click picks a point or a finding.
    private func pointer(_ frame: SurfaceFrame) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                focused = true
                guard !overlay.picking, hypot(value.translation.width, value.translation.height) >= Tokens.Size.dragStart else { return }
                let from = frame.world(value.startLocation), to = frame.world(value.location)
                let box = self.box
                if held == nil, !drawing, overlay.look == .curtain,
                   abs(from.x - (box.minX + box.width * overlay.curtain)) * frame.scale < Tokens.Size.snapDistance * 2 {
                    drawing = true
                }
                if drawing {
                    let share = min(max((to.x - box.minX) / max(box.width, 1), 0), 1)
                    let stop = [0, 0.5, 1].min { abs($0 - share) < abs($1 - share) } ?? share
                    draws.overlay?.curtain = abs(stop - share) * box.width * frame.scale < Tokens.Size.snapDistance ? stop : share
                    return
                }
                let start = held ?? CGPoint(x: overlay.shiftX, y: overlay.shiftY)
                held = start
                var shift = CGPoint(x: start.x + to.x - from.x, y: start.y + to.y - from.y)
                if let settled = overlay.settledShift, hypot(shift.x - settled.x, shift.y - settled.y) < Tokens.Size.snapDistance / frame.scale {
                    shift = CGPoint(x: settled.x, y: settled.y)
                }
                draws.layOverlay(key: "drag") { overlay in
                    overlay.shiftX = shift.x
                    overlay.shiftY = shift.y
                }
            }
            .onEnded { value in
                defer {
                    held = nil
                    drawing = false
                    draws.endEdit()
                }
                guard hypot(value.translation.width, value.translation.height) < Tokens.Size.dragStart else { return }
                let point = frame.world(value.location)
                if overlay.picking {
                    pick(point)
                } else {
                    pointed = true
                    draws.overlay?.finding = overlay.shownFindings.last { $0.rect(pointsPerPixel: points).contains(point) }?.number
                }
            }
    }

    /// One pair of points moves the newer drawing onto the older; a second pair also sets scale and turn about the first.
    private func pick(_ point: CGPoint) {
        picks.append(point)
        guard picks.count % 2 == 0, var next = draws.overlay else { return }
        defer { draws.endEdit() }
        let target = picks[picks.count - 2], source = picks[picks.count - 1]
        if picks.count == 2 {
            next.shiftX += target.x - source.x
            next.shiftY += target.y - source.y
        } else {
            let anchor = picks[0]
            let wanted = CGPoint(x: target.x - anchor.x, y: target.y - anchor.y), found = CGPoint(x: source.x - anchor.x, y: source.y - anchor.y)
            let length = hypot(found.x, found.y)
            guard length > 0 else { return }
            laying.composed(&next, factor: hypot(wanted.x, wanted.y) / length, turn: atan2(wanted.y, wanted.x) - atan2(found.y, found.x),
                            from: anchor, to: anchor)
        }
        let done = picks.count >= 4
        draws.layOverlay { overlay in
            overlay.scale = next.scale
            overlay.degrees = next.degrees
            overlay.shiftX = next.shiftX
            overlay.shiftY = next.shiftY
        }
        if done { draws.overlay?.picking = false }
    }

    /// Arrow keys move the newer drawing by a point, with ⇧ by ten.
    private func nudge(_ press: KeyPress, dx: Double, dy: Double) -> KeyPress.Result {
        if press.modifiers.contains(.option), overlay.look == .curtain, dx != 0 {
            let stops = [0, 0.5, 1.0]
            let next = dx > 0 ? stops.first { $0 > overlay.curtain + 0.001 } : stops.last { $0 < overlay.curtain - 0.001 }
            draws.overlay?.curtain = next ?? overlay.curtain
            return .handled
        }
        let step = press.modifiers.contains(.shift) ? 10.0 : 1.0
        draws.layOverlay(key: "nudge") { overlay in
            overlay.shiftX += dx * step
            overlay.shiftY += dy * step
        }
        return .handled
    }
}

/// Every command of the light table, the same in the right-click menu and the head.
@MainActor
enum OverlayMenu {
    static func entries(_ draws: DrawsState, _ appearance: Appearance) -> [MenuEntry] {
        guard let overlay = draws.overlay else { return [] }
        return [
            .row(MenuItem(id: "overlay.older", label: appearance.text(EditorLayer.compareOlder.key), checked: !draws.isHidden(.compareOlder)) {
                draws.toggle(.compareOlder)
            }),
            .row(MenuItem(id: "overlay.newer", label: appearance.text(EditorLayer.compareNewer.key), checked: !draws.isHidden(.compareNewer)) {
                draws.toggle(.compareNewer)
            }),
            .row(MenuItem(id: "overlay.marks", label: appearance.text(EditorLayer.compareFindings.key), checked: !draws.isHidden(.compareFindings)) {
                draws.toggle(.compareFindings)
            }),
            .separator(id: "overlay.shown"),
            .row(MenuItem(id: "overlay.look.tracing", label: appearance.text(SheetOverlay.Look.tracing.key), checked: overlay.look == .tracing) {
                draws.overlay?.look = .tracing
            }),
            .row(MenuItem(id: "overlay.look.curtain", label: appearance.text(SheetOverlay.Look.curtain.key), meta: Text(verbatim: "⌥← ⌥→"),
                          checked: overlay.look == .curtain) { draws.overlay?.look = .curtain }),
            .separator(id: "overlay.looks"),
            .row(MenuItem(id: "overlay.pick", label: appearance.text("draws.overlay.pick"), meta: Text(verbatim: "P"), checked: overlay.picking) {
                draws.overlay?.picking.toggle()
            }),
            .row(MenuItem(id: "overlay.next", label: appearance.text("draws.overlay.next"), meta: Text(verbatim: "N")) {
                if let next = overlay.nextFinding { draws.overlay?.finding = next.number }
            }),
            .row(MenuItem(id: "overlay.align", label: appearance.text("draws.overlay.align")) { draws.layOverlay { $0.settle() } }),
            .row(MenuItem(id: "overlay.swap", label: appearance.text("draws.overlay.swap")) { draws.overlay?.swap() }),
            .row(MenuItem(id: "overlay.other", label: appearance.text("draws.overlay.other")) { OverlaySheet.choose(draws, appearance) }),
            .separator(id: "overlay.end"),
            .row(MenuItem(id: "overlay.close", label: appearance.text("draws.overlay.close"), meta: Text(verbatim: "⎋")) { draws.overlay = nil }),
        ]
    }
}

/// Right lane of the light table: which drawing prints in which ink, how they lie, and the findings to walk through.
struct OverlayPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let overlay = draws.overlay {
            VStack(alignment: .leading, spacing: 0) {
                BlockHead(key: "draws.overlay.title", detail: status(overlay))
                file("draws.overlay.base", overlay.older)
                file("draws.overlay.against", overlay.newer)
                FieldRow(label: Text(verbatim: appearance.format("draws.overlay.laid", Format.amount(overlay.scale, digits: 3, locale: Format.locale(of: .main)),
                                                                 Format.amount(overlay.degrees, digits: 1, locale: Format.locale(of: .main))))) {
                    TextButton(label: appearance.text("draws.overlay.align"), size: .compact) { draws.layOverlay { $0.settle() } }
                }
                BlockNote(text: appearance.text("draws.overlay.hint"))
                if let comparison = overlay.comparison {
                    if comparison.pairs.count > 1 { pairs(comparison, chosen: overlay.pair) }
                    findings(overlay)
                }
            }
        }
    }

    private func status(_ overlay: SheetOverlay) -> Text {
        if overlay.comparing { return appearance.text("draws.overlay.comparing") }
        return Text(verbatim: appearance.format("draws.overlay.laid", Format.amount(overlay.scale, digits: 3, locale: Format.locale(of: .main)),
                                                Format.amount(overlay.degrees, digits: 1, locale: Format.locale(of: .main))))
    }

    private func file(_ key: String, _ url: URL) -> some View {
        FieldRow(label: appearance.text(key)) {
            Text(verbatim: url.lastPathComponent)
                .designText(\.ink)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func pairs(_ comparison: PlanComparison, chosen: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.overlay.pages")
            ForEach(Array(comparison.pairs.enumerated()), id: \.offset) { index, pair in
                LaneRow(glyph: .doc, label: Text(verbatim: appearance.format("draws.overlay.pair", String(pair.olderPage),
                                                                             pair.newerPage.map(String.init) ?? "–")),
                        selected: index == chosen, count: String(pair.findings.count)) {
                    draws.overlay?.choose(pair: index)
                }
            }
        }
    }

    private func findings(_ overlay: SheetOverlay) -> some View {
        let all = overlay.shownPair?.findings ?? []
        let shared = Set((overlay.shownPair?.groups ?? []).map(\.number))
        let options: [SegmentOption<PlanChange?>] = [SegmentOption(id: nil, label: Text(verbatim: appearance.format("draws.overlay.all", String(all.count))))]
            + PlanChange.allCases.map { change in
                SegmentOption(id: change, label: Text(verbatim: appearance.format(change.key, String(all.filter { $0.change == change }.count))))
            }
        return VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "draws.overlay.findings")
            FieldRow(label: appearance.text("draws.overlay.filter"), line: false) {
                SegmentedControl(options: options, selection: Binding(get: { draws.overlay?.filter }, set: { draws.overlay?.filter = $0 }))
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(overlay.shownFindings) { found in
                    LaneRow(letters: String(found.number), label: appearance.text(found.change.key + ".one"),
                            selected: found.number == overlay.finding,
                            count: shared.contains(found.group) ? appearance.format("draws.overlay.group", String(found.group)) : nil) {
                        draws.overlay?.finding = found.number
                    }
                }
            }
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.upArrow, phases: .down) { _ in
                draws.overlay?.finding = overlay.previousFinding?.number
                return .handled
            }
            .onKeyPress(.downArrow, phases: .down) { _ in
                draws.overlay?.finding = overlay.nextFinding?.number
                return .handled
            }
        }
    }
}

/// Steps through the findings of the light table: back, where one stands, forward.
struct OverlayPager: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let overlay = draws.overlay, let pair = overlay.shownPair, !pair.findings.isEmpty, !draws.isHidden(.compareFindings) {
            PagerBar(label: Text(verbatim: appearance.format("draws.overlay.place", String(overlay.findingPlace), String(overlay.shownFindings.count))),
                     previousHelp: appearance.string("draws.overlay.previous"), nextHelp: appearance.string("draws.overlay.next"),
                     previous: { draws.overlay?.finding = overlay.previousFinding?.number },
                     next: { draws.overlay?.finding = overlay.nextFinding?.number })
                .padding(.bottom, CGFloat(Tokens.Spacing.step12))
        }
    }
}
