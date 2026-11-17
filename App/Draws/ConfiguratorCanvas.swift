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
    @State private var resizing: Resize?
    @State private var moving: Move?
    @FocusState private var focused: Bool
    @State private var addAnchor = AnchorBox()

    struct Resize: Equatable {
        let index: Int
        let width: Int
    }

    struct Move: Equatable {
        let index: Int
        let offset: Double
    }

    var body: some View {
        @Bindable var draws = draws
        let segments = shown(draws.segments)
        let total = SegmentParser.total(segments)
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
            if !segments.isEmpty, total > 0 {
                elevation(segments, total: total)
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
    }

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

    private func elevation(_ segments: [Segment], total: Int) -> some View {
        let width = CGFloat(min(Tokens.Size.elevationMaxWidth, max(Tokens.Size.elevationMinWidth, Double(total) * Tokens.Ratio.elevationScale)))
        let stroke = CGFloat(Tokens.Size.segmentStroke)
        let radius = CGFloat(Tokens.Radius.stroke)
        let zone = draws.zone
        return VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: radius)
                .fill(appearance.color(\.ink))
                .frame(height: CGFloat(Tokens.Size.segmentTopHeight))
                .opacity(draws.isHidden(.top) ? Tokens.Opacity.canvasHidden : 1)
            HStack(spacing: -stroke) {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    let fits = zone?.compartments(at: index) ?? []
                    let kind = fits.isEmpty ? DrawsText.kind(segment, appearance) : fits.map { DrawsText.fit($0, appearance) }.joined(separator: ", ")
                    SegmentTile(face: DrawsText.face(segment, fits: fits), label: Text(verbatim: kind),
                                help: Text(verbatim: appearance.format("draws.segment.label", String(index + 1), Format.number(segment.width), kind)),
                                selected: index == draws.selectedSegment) {
                        draws.selectSegment(index)
                        focused = true
                    }
                    .frame(width: share(width, segment, total: total))
                    .offset(x: CGFloat(moving?.index == index ? moving?.offset ?? 0 : 0))
                    .zIndex(moving?.index == index ? 1 : 0)
                    .simultaneousGesture(move(index, segments: segments, scale: Double(width) / Double(total)))
                    .overlay(alignment: .trailing) { handle(index, base: draws.segments.indices.contains(index) ? draws.segments[index].width : segment.width, scale: Double(width) / Double(total)) }
                }
            }
            .frame(height: CGFloat(Tokens.Size.segmentHeight))
            .opacity(draws.isHidden(.base) ? Tokens.Opacity.canvasHidden : 1)
            .overlay(alignment: .trailing) {
                SymbolButton(help: appearance.string("draws.library.add"), glyph: .plus) { addAnchor.showMenu(addEntries) }
                    .background(AnchorMarker(box: addAnchor))
                    .offset(x: CGFloat(Tokens.Size.symbolSize + Tokens.Spacing.step8))
            }
            Rectangle()
                .fill(appearance.color(\.inkSecondary))
                .frame(height: CGFloat(Tokens.Size.segmentPlinthHeight))
                .padding(.horizontal, CGFloat(Tokens.Size.segmentPlinthInset))
                .opacity(draws.isHidden(.plinth) ? Tokens.Opacity.canvasHidden : 1)
            HStack(spacing: 0) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Text(verbatim: Format.number(segment.width))
                        .designText(\.ink, size: Tokens.TextSize.small)
                        .monospacedDigit()
                        .lineLimit(1)
                        .frame(width: share(width, segment, total: total))
                        .padding(.top, CGFloat(Tokens.Spacing.step4))
                        .overlay(alignment: .leading) {
                            Rectangle().fill(appearance.color(\.inkTertiary)).frame(width: CGFloat(Tokens.Size.hairline))
                        }
                }
            }
            .padding(.top, CGFloat(Tokens.Spacing.step10))
            .overlay(alignment: .top) { Hairline(tone: \.inkTertiary) }
            Text(verbatim: appearance.format("draws.sum", Format.number(total)))
                .designText(\.inkSecondary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .padding(.top, CGFloat(Tokens.Spacing.step8))
        }
        .frame(width: width)
        .animation(resizing == nil && moving == nil ? appearance.ease(Tokens.Duration.toggle) : nil, value: segments)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.delete) {
            draws.removeSegment(at: draws.selectedSegment)
            return .handled
        }
        .onKeyPress(keys: ["d"]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            draws.duplicateSegment(at: draws.selectedSegment)
            return .handled
        }
    }

    private var addEntries: [MenuEntry] {
        let place = draws.segments.isEmpty ? 0 : draws.selectedSegment + 1
        let fallback = draws.selected?.width ?? draws.setup.widths.first ?? 0
        let cabinets = draws.library()
        var entries: [MenuEntry] = cabinets.map { cabinet in
            let width = cabinet.width ?? fallback
            return .row(MenuItem(id: cabinet.id, label: Text(verbatim: cabinet.name),
                                 meta: Text(verbatim: appearance.format("draws.library.meta", cabinet.code, Format.number(width), cabinet.library))) {
                draws.insertSegment(width: width, code: cabinet.code, at: place)
                focused = true
            })
        }
        if cabinets.isEmpty {
            entries.append(.row(MenuItem(id: "library.empty", label: appearance.text("draws.library.empty")) {}))
        }
        entries.append(.separator(id: "widths"))
        entries += draws.setup.widths.map { width in
            .row(MenuItem(id: "width." + String(width), label: Text(verbatim: appearance.format("draws.value.mm", Format.number(width)))) {
                draws.insertSegment(width: width, code: "", at: place)
                focused = true
            })
        }
        return entries
    }

    private func shown(_ segments: [Segment]) -> [Segment] {
        guard let resizing, segments.indices.contains(resizing.index) else { return segments }
        var copy = segments
        copy[resizing.index].width = resizing.width
        return copy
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

    private func move(_ index: Int, segments: [Segment], scale: Double) -> some Gesture {
        DragGesture(minimumDistance: Tokens.Spacing.step8)
            .onChanged { value in moving = Move(index: index, offset: Double(value.translation.width)) }
            .onEnded { value in
                defer { moving = nil }
                guard scale > 0 else { return }
                var start = 0.0
                let starts = segments.map { segment in
                    defer { start += Double(segment.width) }
                    return start
                }
                guard starts.indices.contains(index) else { return }
                let center = starts[index] + Double(segments[index].width) / 2 + Double(value.translation.width) / scale
                let target = starts.lastIndex { $0 <= center } ?? 0
                draws.moveSegment(from: index, to: target)
                focused = true
            }
    }

    private func share(_ width: CGFloat, _ segment: Segment, total: Int) -> CGFloat {
        width * CGFloat(segment.width) / CGFloat(total)
    }
}
