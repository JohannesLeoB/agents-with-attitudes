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

        var hang: Double? { boxes.filter(\.wall).map(\.z).min() }

        func frame(_ box: Kitchen.Box) -> CGRect {
            CGRect(x: box.x * scale, y: (top - box.z - box.height) * scale, width: box.width * scale, height: box.height * scale)
        }

        func lane(_ wall: Bool) -> [Int] {
            boxes.indices.filter { boxes[$0].wall == wall }.sorted { boxes[$0].x < boxes[$1].x }
        }
    }

    @MainActor
    final class Row {
        var frame: CGRect = .null
        var elevation: Elevation?
        var zone = 0
        var hole: Int?
        var source: Int?

        func aim(_ pointer: CGPoint) -> DrawsSpot? {
            guard let elevation, !frame.isNull, elevation.scale > 0 else { return DrawsSpot(zone: zone, gap: 0) }
            let scale = elevation.scale
            let reach = Double(pointer.x - frame.minX) / scale
            let rise = elevation.top - Double(pointer.y - frame.minY) / scale
            let walls = elevation.lane(true).filter { $0 != hole }
            let wall = !walls.isEmpty && rise >= (elevation.hang ?? .infinity)
            let lane = wall ? walls : elevation.lane(false).filter { $0 != hole }
            let boxes = elevation.boxes
            guard let last = lane.last else { return spot(boxes.count - (hole == nil ? 0 : 1)) }
            let before = lane.filter { settled($0) + boxes[$0].width / 2 < reach }.count
            return spot(before < lane.count ? kept(lane[before]) : kept(last) + 1)
        }

        private func settled(_ index: Int) -> Double {
            guard let elevation, let hole, elevation.boxes.indices.contains(hole) else { return elevation?.boxes[index].x ?? 0 }
            let box = elevation.boxes[index]
            let gap = elevation.boxes[hole]
            return box.wall == gap.wall && box.x > gap.x ? box.x - gap.width : box.x
        }

        func holeFrame() -> CGRect? {
            guard let hole, let elevation, !frame.isNull, elevation.boxes.indices.contains(hole) else { return nil }
            return elevation.frame(elevation.boxes[hole]).offsetBy(dx: frame.minX, dy: frame.minY)
        }

        private func kept(_ index: Int) -> Int {
            hole.map { index > $0 ? index - 1 : index } ?? index
        }

        private func spot(_ gap: Int) -> DrawsSpot {
            DrawsSpot(zone: zone, gap: source.map { gap >= $0 ? gap + 1 : gap } ?? gap)
        }
    }

    var body: some View {
        @Bindable var draws = draws
        let lifted = drag.shown(zone: draws.selectedZone, in: draws)
        let zone = lifted?.zone ?? shown(draws.zone)
        let hole = lifted?.hole
        let elevation = zone.flatMap(measure)
        let column = VStack(spacing: CGFloat(Tokens.Spacing.step24)) {
            VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                if draws.zones.count > 1 {
                    line("draws.zone") {
                        InputField(text: $draws.zoneName, placeholder: Text(verbatim: zonePrompt), labelKey: "draws.zone")
                    }
                }
                line("draws.segments") {
                    InputField(text: $draws.shorthand, placeholder: appearance.text("draws.segments.prompt"), labelKey: "draws.segments")
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: CGFloat(Tokens.Size.formColumnMaxWidth))
            if let zone, let elevation {
                drawing(zone, elevation, hole: hole)
            } else if let zone, let failure = failure(zone) {
                Text(verbatim: failure)
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
            }
            if let caption = roomCaption {
                Text(verbatim: caption)
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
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
            drag.landings[Self.landing] = DrawsLanding(frame: frame, aim: { [row] pointer in row.aim(pointer) }, hole: { [row] in row.holeFrame() })
        }
        .onChange(of: draws.selectedZone, initial: true) { _, zone in
            row.zone = zone
            widthEdit = nil
        }
        .onChange(of: elevation?.boxes, initial: true) { _, _ in row.elevation = elevation }
        .onChange(of: hole, initial: true) { _, hole in
            row.hole = hole
            row.source = drag.load?.source(in: draws.selectedZone)
        }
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
        let caption = appearance.format("draws.room.caption", arguments: values)
        guard let width = room.width, let total = draws.zone?.total, total > 0 else { return caption }
        let rest = width - total
        return Format.join([caption, appearance.format(rest >= 0 ? "draws.room.rest" : "draws.room.over", Format.number(abs(rest)))])
    }

    private func line<Field: View>(_ key: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Text(verbatim: appearance.string(key))
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
                .lineLimit(1)
                .frame(width: CGFloat(Tokens.Size.fieldLabelMinWidth), alignment: .leading)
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
            return DrawsText.drawingFailed(error, appearance)
        }
    }

    private func drawing(_ zone: Zone, _ elevation: Elevation, hole: Int?) -> some View {
        let boxes = elevation.boxes
        let scale = elevation.scale
        let floor = boxes.filter(\.floor)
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
                        .opacity(index == hole ? (drag.phase == .floating ? Tokens.Opacity.dragSource : 0) : 1)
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
                .designText(\.inkSecondary, Tokens.TextStyle.caption)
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
        .simultaneousGesture(TapGesture(count: 2).onEnded { beginWidth(index) })
        .simultaneousGesture(lift(index, name: name, frame: frame))
        .overlay(alignment: .bottom) {
            if widthEdit == index { widthField(index, width: frame.width) }
        }
        .overlay(alignment: .trailing) { handle(index, base: base, scale: frame.width / CGFloat(max(width, 1))) }
        .opacity(draws.isHidden(.base) ? Tokens.Opacity.canvasHidden : 1)
        .offset(x: frame.minX, y: frame.minY)
    }

    private func widths(_ zone: Zone, _ elevation: Elevation, wall: Bool) -> some View {
        let scale = elevation.scale
        return ZStack(alignment: .topLeading) {
            ForEach(elevation.lane(wall), id: \.self) { index in
                let box = elevation.boxes[index]
                Text(verbatim: Format.number(Int(box.width.rounded())))
                    .designText(\.ink, Tokens.TextStyle.caption)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(width: CGFloat(box.width * scale))
                    .padding(.top, CGFloat(Tokens.Spacing.step4))
                    .overlay(alignment: .leading) {
                        Hairline(tone: \.inkTertiary, upright: true)
                    }
                    .offset(x: CGFloat(box.x * scale))
            }
        }
        .frame(width: CGFloat(elevation.width), alignment: .topLeading)
    }

    private func widthField(_ index: Int, width: CGFloat) -> some View {
        InputField(text: $widthText, placeholder: nil, labelKey: "draws.field.width", focus: $widthFocused)
            .monospacedDigit()
            .frame(width: max(width, CGFloat(Tokens.Size.inlineFieldMinWidth)))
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
            .frame(width: CGFloat(Tokens.Size.resizeHandleWidth))
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard scale > 0 else { return }
                    let free = Int((Double(base) + Double(value.translation.width) / scale).rounded())
                    resizing = Resize(index: index, width: snapped(max(free, SegmentParser.segmentMinimum), scale: scale))
                }
                .onEnded { _ in
                    if let resizing { draws.setWidth(resizing.width, at: resizing.index) }
                    resizing = nil
                })
            .accessibilityHidden(true)
    }

    private func snapped(_ width: Int, scale: Double) -> Int {
        let reach = Tokens.Size.snapDistance / scale
        return draws.setup.widths.min { abs($0 - width) < abs($1 - width) }.flatMap { abs(Double($0 - width)) <= reach ? $0 : nil } ?? width
    }

    private func lifted(_ index: Int) -> Bool {
        drag.phase != .idle && drag.load?.source(in: draws.selectedZone) == index
    }

    private func lift(_ index: Int, name: String, frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart), coordinateSpace: .global)
            .onChanged { value in
                if drag.phase == .idle {
                    drag.appearance = appearance
                    let zone = draws.selectedZone
                    let global = frame.offsetBy(dx: row.frame.minX, dy: row.frame.minY)
                    guard let token = draws.token(zone: zone, at: index),
                          drag.lift(.placed(zone: zone, index: index, token: token, name: name), from: global, pointer: value.startLocation,
                                    front: true) else { return }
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
