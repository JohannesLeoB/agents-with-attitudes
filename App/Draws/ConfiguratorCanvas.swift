import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct ConfiguratorCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    @State private var resizing: Resize?
    @State private var widthEdit: Int?
    @State private var widthText = ""
    @FocusState private var focused: Bool
    @FocusState private var widthFocused: Bool
    @State private var addAnchor = AnchorBox()
    @State private var row = Row()

    struct Resize: Equatable {
        let index: Int
        let width: Int
    }

    struct Elevation {
        let boxes: [Kitchen.Box]
        let scale: Double
        let top: Double
        let extent: Double
        let worktop: Double

        var width: Double { extent * scale }

        var height: Double { top * scale }

        var hang: Double? { boxes.filter { $0.mount == Self.wallMount }.map(\.z).min() }

        func frame(_ box: Kitchen.Box) -> CGRect {
            CGRect(x: box.x * scale, y: (top - box.z - box.height) * scale, width: box.width * scale, height: box.height * scale)
        }

        func lane(_ wall: Bool) -> [Int] {
            boxes.indices.filter { (boxes[$0].mount == Self.wallMount) == wall }.sorted { boxes[$0].x < boxes[$1].x }
        }

        static let wallMount = "wall"
    }

    @MainActor
    final class Row {
        var frame: CGRect = .null
        var elevation: Elevation?
        var zone = 0

        func aim(_ pointer: CGPoint, in canvas: CGRect) -> DrawsAim? {
            guard let elevation, !frame.isNull, elevation.scale > 0 else {
                let height = CGFloat(Tokens.Size.segmentHeight)
                return DrawsAim(spot: DrawsSpot(zone: zone, gap: 0), line: CGRect(x: canvas.midX, y: canvas.midY - height / 2, width: 0, height: height))
            }
            let scale = elevation.scale
            let reach = Double(pointer.x - frame.minX) / scale
            let rise = elevation.top - Double(pointer.y - frame.minY) / scale
            let walls = elevation.lane(true)
            let wall = !walls.isEmpty && rise >= (elevation.hang ?? .infinity)
            let lane = wall ? walls : elevation.lane(false)
            guard let last = lane.last else {
                return DrawsAim(spot: DrawsSpot(zone: zone, gap: elevation.boxes.count), line: CGRect(x: frame.maxX, y: frame.minY, width: 0, height: frame.height))
            }
            let boxes = elevation.boxes
            let before = lane.filter { boxes[$0].x + boxes[$0].width / 2 < reach }.count
            let gap = before < lane.count ? lane[before] : last + 1
            let edge = before < lane.count ? boxes[lane[before]].x : boxes[last].x + boxes[last].width
            let span = lane.map { elevation.frame(boxes[$0]) }.reduce(CGRect.null) { $0.union($1) }
            return DrawsAim(spot: DrawsSpot(zone: zone, gap: gap),
                            line: CGRect(x: frame.minX + CGFloat(edge * scale), y: frame.minY + span.minY, width: 0, height: span.height))
        }
    }

    var body: some View {
        @Bindable var draws = draws
        let zone = shown(draws.zone)
        let elevation = zone.flatMap(measure)
        let column = VStack(spacing: CGFloat(Tokens.Spacing.step24)) {
            VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                line("draws.zone") {
                    InputField(text: $draws.zoneName, placeholder: Text(verbatim: zonePrompt), labelKey: "draws.zone")
                }
                line("draws.segments") {
                    InputField(text: $draws.shorthand, placeholder: appearance.text("draws.segments.prompt"), labelKey: "draws.segments")
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: CGFloat(Tokens.Size.segmentFieldWidth))
            if let zone, let elevation {
                drawing(zone, elevation)
            } else if let zone, let failure = failure(zone) {
                Text(verbatim: failure)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
            }
            if let caption = roomCaption {
                Text(verbatim: caption)
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
            }
        }
        .padding(CGFloat(Tokens.Spacing.step32))
        .frame(maxWidth: .infinity)
        ZStack {
            if draws.underlay, draws.room.kind == .photo, let data = draws.photo, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .opacity(Tokens.Opacity.canvasUnderlay)
                    .padding(CGFloat(Tokens.Spacing.step16))
                    .allowsHitTesting(false)
                    .accessibilityLabel(appearance.text("draws.room.photo"))
            }
            ViewThatFits(in: .vertical) {
                column.frame(maxHeight: .infinity)
                ScrollView { column }.scrollIndicators(.never)
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            drag.landings[Self.landing] = DrawsLanding(frame: frame) { [row] pointer in row.aim(pointer, in: frame) }
        }
        .onChange(of: draws.selectedZone, initial: true) { _, zone in
            row.zone = zone
            widthEdit = nil
        }
        .onChange(of: elevation?.boxes, initial: true) { _, _ in row.elevation = elevation }
        .onDisappear { drag.landings[Self.landing] = nil }
    }

    private static let landing = "configurator"

    private var zonePrompt: String {
        appearance.format("draws.zone.default", String(draws.selectedZone + 1))
    }

    private var roomCaption: String? {
        let room = draws.room
        guard room.kind == .free, room.measured else { return nil }
        let values = RoomMeasure.allCases.map { room[$0].map(Format.number) ?? appearance.string("draws.room.open") }
        return appearance.format("draws.room.caption", arguments: values)
    }

    private func line<Field: View>(_ key: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Text(verbatim: appearance.string(key))
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .frame(width: CGFloat(Tokens.Size.inspectorLabelWidth), alignment: .leading)
            field()
        }
    }

    private func measure(_ zone: Zone) -> Elevation? {
        let boxes = PlanEngine.boxes(zone, packs: draws.packs, library: draws.library())
        guard let pack = draws.packs.kitchen, !boxes.isEmpty else { return nil }
        let worktop = pack.heights.worktop
        let extent = boxes.map { $0.x + $0.width }.max() ?? 0
        let top = boxes.map { $0.z + $0.height + ($0.worktop ? worktop : 0) }.max() ?? 0
        guard extent > 0, top > 0 else { return nil }
        let wide = min(Tokens.Size.elevationMaxWidth, max(Tokens.Size.elevationMinWidth, extent * Tokens.Ratio.elevationScale))
        let scale = min(wide / extent, Tokens.Size.elevationMaxHeight / top)
        return Elevation(boxes: boxes, scale: scale, top: top, extent: extent, worktop: worktop)
    }

    private func failure(_ zone: Zone) -> String? {
        guard !zone.parsed.isEmpty else { return nil }
        do {
            _ = try PlanEngine.parts(zone, setup: draws.setup, packs: draws.packs, library: draws.library())
            return nil
        } catch {
            return appearance.format("draws.plan.drawingFailed", String(describing: error))
        }
    }

    private func drawing(_ zone: Zone, _ elevation: Elevation) -> some View {
        let boxes = elevation.boxes
        let scale = elevation.scale
        let floor = boxes.filter { $0.mount != Elevation.wallMount }
        return VStack(spacing: 0) {
            if !elevation.lane(true).isEmpty {
                widths(zone, elevation, wall: true)
                    .padding(.bottom, CGFloat(Tokens.Spacing.step10))
                    .overlay(alignment: .bottom) { Hairline(tone: \.inkTertiary) }
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            ZStack(alignment: .topLeading) {
                ForEach(Array(floor.enumerated()), id: \.offset) { _, box in
                    Rectangle()
                        .fill(appearance.color(\.inkSecondary))
                        .frame(width: CGFloat(box.width * scale), height: CGFloat(box.z * scale))
                        .offset(x: CGFloat(box.x * scale), y: CGFloat((elevation.top - box.z) * scale))
                        .opacity(draws.isHidden(.plinth) ? Tokens.Opacity.canvasHidden : 1)
                }
                ForEach(Array(floor.filter(\.worktop).enumerated()), id: \.offset) { _, box in
                    Rectangle()
                        .fill(appearance.color(\.ink))
                        .frame(width: CGFloat(box.width * scale), height: CGFloat(elevation.worktop * scale))
                        .offset(x: CGFloat(box.x * scale), y: CGFloat((elevation.top - box.z - box.height - elevation.worktop) * scale))
                        .opacity(draws.isHidden(.top) ? Tokens.Opacity.canvasHidden : 1)
                }
                ForEach(boxes.indices, id: \.self) { index in
                    tile(zone, at: index, frame: elevation.frame(boxes[index]))
                }
            }
            .frame(width: CGFloat(elevation.width), height: CGFloat(elevation.height), alignment: .topLeading)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [row] frame in row.frame = frame }
            .overlay(alignment: .bottomTrailing) {
                SymbolButton(help: appearance.string("draws.width.add"), glyph: .plus) { addAnchor.showMenu(addEntries) }
                    .background(AnchorMarker(box: addAnchor))
                    .offset(x: CGFloat(Tokens.Size.symbolSize + Tokens.Spacing.step8))
            }
            widths(zone, elevation, wall: false)
                .padding(.top, CGFloat(Tokens.Spacing.step10))
                .overlay(alignment: .top) { Hairline(tone: \.inkTertiary) }
            Text(verbatim: appearance.format("draws.sum", Format.number(zone.total)))
                .designText(\.inkSecondary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .padding(.top, CGFloat(Tokens.Spacing.step8))
        }
        .frame(width: CGFloat(elevation.width))
        .animation(resizing == nil ? appearance.ease(Tokens.Duration.toggle) : nil, value: boxes)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.delete) {
            guard widthEdit == nil else { return .ignored }
            draws.removeSegment(at: draws.selectedSegment)
            return .handled
        }
        .onKeyPress(keys: ["d"]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            draws.duplicateSegment(at: draws.selectedSegment)
            return .handled
        }
    }

    private func tile(_ zone: Zone, at index: Int, frame: CGRect) -> some View {
        let segments = zone.parsed
        let width = segments.indices.contains(index) ? segments[index].width : 0
        let name = DrawsText.label(draws, zone: zone, at: index, appearance)
        let base = draws.segments.indices.contains(index) ? draws.segments[index].width : width
        return SegmentTile(face: DrawsText.face(zone, at: index, draws), label: Text(verbatim: name),
                           help: Text(verbatim: appearance.format("draws.segment.label", String(index + 1), Format.number(width), name)),
                           selected: index == draws.selectedSegment) {
            draws.selectSegment(index)
            focused = true
        }
        .frame(width: frame.width, height: frame.height)
        .overlay {
            RightClickOverlay { point in
                CabinetMenu.show(draws, at: index, point: point, appearance: appearance) { beginWidth(index) }
            }
        }
        .overlay(alignment: .bottom) {
            if widthEdit == index { widthField(index, width: frame.width) }
        }
        .overlay(alignment: .trailing) { handle(index, base: base, scale: frame.width / CGFloat(max(width, 1))) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { beginWidth(index) })
        .opacity(lifted(index) ? Tokens.Opacity.dragGhost : 1)
        .simultaneousGesture(lift(index, name: name))
        .opacity(draws.isHidden(.base) ? Tokens.Opacity.canvasHidden : 1)
        .offset(x: frame.minX, y: frame.minY)
    }

    private func widths(_ zone: Zone, _ elevation: Elevation, wall: Bool) -> some View {
        let scale = elevation.scale
        return ZStack(alignment: .topLeading) {
            ForEach(elevation.lane(wall), id: \.self) { index in
                let box = elevation.boxes[index]
                Text(verbatim: Format.number(Int(box.width.rounded())))
                    .designText(\.ink, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(width: CGFloat(box.width * scale))
                    .padding(.top, CGFloat(Tokens.Spacing.step4))
                    .overlay(alignment: .leading) {
                        Rectangle().fill(appearance.color(\.inkTertiary)).frame(width: CGFloat(Tokens.Size.hairline))
                    }
                    .offset(x: CGFloat(box.x * scale))
            }
        }
        .frame(width: CGFloat(elevation.width), alignment: .topLeading)
    }

    private func widthField(_ index: Int, width: CGFloat) -> some View {
        InputField(text: $widthText, placeholder: nil, labelKey: "draws.field.width", focus: $widthFocused)
            .monospacedDigit()
            .frame(width: max(width, CGFloat(Tokens.Size.segmentWidthField)))
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            .background(appearance.color(\.lane))
            .onSubmit { commitWidth(index) }
            .onExitCommand { widthEdit = nil }
            .onAppear { widthFocused = true }
            .onChange(of: widthFocused) { _, now in if !now { widthEdit = nil } }
    }

    private func beginWidth(_ index: Int) {
        guard draws.segments.indices.contains(index) else { return }
        draws.selectSegment(index)
        widthText = String(draws.segments[index].width)
        widthEdit = index
    }

    private func commitWidth(_ index: Int) {
        let digits = widthText.filter(\.isNumber)
        if let width = Int(digits), width > 0 { draws.setWidth(width, at: index) }
        widthEdit = nil
        focused = true
    }

    private var addEntries: [MenuEntry] {
        let place = draws.segments.isEmpty ? 0 : draws.selectedSegment + 1
        return draws.setup.widths.map { width in
            .row(MenuItem(id: "width." + String(width), label: Text(verbatim: appearance.format("draws.value.mm", Format.number(width)))) {
                draws.insertSegment(width: width, code: "", at: place)
                focused = true
            })
        }
    }

    private func shown(_ zone: Zone?) -> Zone? {
        guard var zone, let resizing else { return zone }
        zone.segments = SegmentParser.replacingWidth(in: zone.segments, at: resizing.index, with: resizing.width)
        return zone
    }

    private func handle(_ index: Int, base: Int, scale: Double) -> some View {
        Color.clear
            .frame(width: CGFloat(Tokens.Spacing.step8))
            .contentShape(Rectangle())
            .onHover { inside in inside ? NSCursor.resizeLeftRight.push() : NSCursor.pop() }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard scale > 0 else { return }
                    let free = Int((Double(base) + Double(value.translation.width) / scale).rounded())
                    resizing = Resize(index: index, width: snapped(max(free, 1), scale: scale))
                }
                .onEnded { _ in
                    if let resizing { draws.setWidth(resizing.width, at: resizing.index) }
                    resizing = nil
                })
            .accessibilityHidden(true)
    }

    private func snapped(_ width: Int, scale: Double) -> Int {
        let reach = Tokens.Spacing.step8 / scale
        return draws.setup.widths.min { abs($0 - width) < abs($1 - width) }.flatMap { abs(Double($0 - width)) <= reach ? $0 : nil } ?? width
    }

    private func lifted(_ index: Int) -> Bool {
        guard drag.phase != .idle, case .placed(let zone, let at, _, _)? = drag.load else { return false }
        return zone == draws.selectedZone && at == index
    }

    private func lift(_ index: Int, name: String) -> some Gesture {
        DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart), coordinateSpace: .global)
            .onChanged { value in
                if drag.phase == .idle {
                    drag.still = appearance.still
                    let zone = draws.selectedZone
                    guard let token = draws.token(zone: zone, at: index),
                          drag.lift(.placed(zone: zone, index: index, token: token, name: name), at: value.startLocation) else { return }
                    draws.selectSegment(index)
                }
                guard drag.phase == .floating, lifted(index) else { return }
                drag.follow(value.location)
            }
            .onEnded { _ in
                drag.release()
                guard lifted(index) else { return }
                drag.drop(into: draws)
                focused = true
            }
    }
}
