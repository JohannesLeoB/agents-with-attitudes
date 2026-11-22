import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

struct PlanSheet: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let variant: Variant
    let unit: Double
    let date: Date
    let printed: Bool
    var drag: DrawsDrag?

    private var sheet: SheetTemplate { draws.setup.sheet }

    private var type: Double { unit / PlanEngine.pointsPerMillimetre }

    private func shown(_ layer: EditorLayer) -> Double {
        !printed && draws.isHidden(layer) ? Tokens.Opacity.canvasHidden : 1
    }

    var body: some View {
        let scale = draws.planScale
        SheetPaper(width: sheet.width * unit, height: sheet.height * unit, margin: sheet.margin * unit, stroke: sheet.thick * unit,
                   lifted: !printed) {
            HStack(alignment: .top, spacing: 0) {
                drawing(scale: scale)
                    .frame(width: CGFloat((sheet.width - sheet.margin * 2 - sheet.column) * unit),
                           height: CGFloat((sheet.height - sheet.margin * 2) * unit), alignment: .topLeading)
                Rectangle()
                    .fill(appearance.color(\.sheetInk))
                    .frame(width: CGFloat(sheet.thin * unit), height: CGFloat((sheet.height - sheet.margin * 2) * unit))
                column(scale: scale)
                    .frame(width: CGFloat((sheet.column - sheet.thin) * unit), height: CGFloat((sheet.height - sheet.margin * 2) * unit),
                           alignment: .topLeading)
            }
        }
    }

    @ViewBuilder
    private func drawing(scale: Int?) -> some View {
        let gap = sheet.gap * unit
        let rows = Array(variant.zones.enumerated()).filter { !$0.element.parsed.isEmpty }
        if draws.planReady, !rows.isEmpty {
            let size = PlanEngine.rowSize(sheet, rows: rows.count)
            VStack(alignment: .leading, spacing: CGFloat(gap)) {
                ForEach(rows, id: \.element.id) { index, zone in
                    VStack(alignment: .leading, spacing: 0) {
                        note(DrawsText.zone(zone, at: index, appearance), size: sheet.titleSize, weight: Tokens.Weight.medium, tone: \.sheetInk)
                            .frame(height: CGFloat(gap), alignment: .topLeading)
                        zoneDrawing(zone, at: index, size: size, scale: scale)
                            .frame(width: CGFloat(Double(size.width) * unit), height: CGFloat(Double(size.height) * unit), alignment: .topLeading)
                    }
                }
            }
            .padding(CGFloat(gap))
        } else {
            note(appearance.string((draws.planGap ?? .noZone).key), size: sheet.textSize,
                 weight: Tokens.Weight.regular, tone: \.sheetInkTertiary)
                .padding(CGFloat(gap))
        }
    }

    @ViewBuilder
    private func zoneDrawing(_ zone: Zone, at index: Int, size: CGSize, scale: Int?) -> some View {
        let made = Result { try Self.drawing(draws, zone: zone, at: index, size: size, scale: scale, printed: printed) }
        switch made {
        case .success(let drawn?):
            if let drag, !printed {
                let cells = (draws.packs.layout(draws.layout)?.cells ?? []).map { cell in
                    CGRect(x: cell.x * drawn.width, y: cell.y * drawn.height, width: cell.width * drawn.width, height: cell.height * drawn.height)
                }
                PlanZone(draws: draws, drag: drag, sheet: drawn, cells: cells, unit: unit, zone: index) { id in
                    if let item = Kitchen.slot(id, prefix: PlanEngine.prefix(index))?.item {
                        if index != draws.selectedZone { draws.selectZone(index) }
                        draws.selectSegment(item)
                    }
                    accent(id)
                }
                .opacity(shown(.view))
            } else {
                SheetDrawing(sheet: drawn, unit: unit)
                    .opacity(shown(.view))
            }
        case .success(nil):
            Color.clear
        case .failure(let error):
            note(DrawsText.drawingFailed(error, appearance), size: sheet.textSize, weight: Tokens.Weight.regular,
                 tone: \.sheetInkTertiary)
        }
    }

    static func drawing(_ draws: DrawsState, zone: Zone, at index: Int, size: CGSize, scale: Int?, printed: Bool) throws -> Sheet? {
        let style = SheetDrawing.current(draws)
        return try PlanEngine.drawing(zone, setup: draws.setup, packs: draws.packs, library: draws.library(), prefix: PlanEngine.prefix(index),
                                      layout: draws.layout, size: size, scale: scale.map(Double.init),
                                      look: style?.view ?? ViewSpec(kind: .iso), style: style.flatMap { own in draws.packs.ci.map { own.iso($0.iso) } },
                                      dimensions: printed || !draws.isHidden(.dimensions), fonts: SheetDrawing.fonts,
                                      hidden: printed ? [] : draws.hiddenParts)
    }

    private func accent(_ id: String) {
        guard let variant = draws.current,
              PlanEngine.fronts(variant, setup: draws.setup, packs: draws.packs, library: draws.library()).contains(where: { $0.id == id }),
              var style = SheetDrawing.current(draws) else { return }
        style.accent = style.accent == id ? nil : id
        draws.restyle(style)
    }

    private func note(_ text: String, size: Double, weight: Int, tone: KeyPath<Colors, ColorValue>) -> some View {
        Text(verbatim: text)
            .font(.face(size * type, weight: weight))
            .foregroundStyle(appearance.color(tone))
            .lineLimit(2)
    }

    private func column(scale: Int?) -> some View {
        let gap = sheet.gap * unit
        return VStack(alignment: .leading, spacing: CGFloat(gap)) {
            logo
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: CGFloat(sheet.logoHeight * unit))
            VStack(alignment: .leading, spacing: CGFloat(gap)) {
                ForEach(DrawsText.lists(variant, draws, appearance).filter { !$0.lines.isEmpty }) { list in
                    VStack(alignment: .leading, spacing: CGFloat(gap / 2)) {
                        Text(verbatim: list.title.uppercased(with: appearance.locale))
                            .font(.face(sheet.labelSize * type, weight: Tokens.Weight.medium))
                            .foregroundStyle(appearance.color(\.sheetInkTertiary))
                        ForEach(Array(list.lines.enumerated()), id: \.offset) { _, line in
                            Text(verbatim: line)
                                .font(.face(sheet.textSize * type))
                                .foregroundStyle(appearance.color(\.sheetInk))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .opacity(shown(.legend))
            Spacer(minLength: 0)
            TitleBlock(cells: DrawsText.cells(draws, variant, scale: scale, date: date, appearance), stamp: DrawsText.stamp(variant.stage, appearance),
                       labelSize: sheet.labelSize * type, textSize: sheet.textSize * type, stampSize: sheet.stampSize * type,
                       stroke: sheet.thin * unit, pad: gap / 2)
                .opacity(shown(.titleBlock))
        }
        .padding(CGFloat(gap))
    }

    @ViewBuilder
    private var logo: some View {
        if let image = SheetLogo.image(sheet.logo) {
            Image(nsImage: image).resizable().scaledToFit()
        } else {
            Color.clear
        }
    }
}

struct PlanZone: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    let sheet: Sheet
    let cells: [CGRect]
    let unit: Double
    let zone: Int
    let pick: (String) -> Void
    @State private var spot = Spot()

    @MainActor
    final class Spot {
        var frame: CGRect = .null
        var picks: [Pick] = []
        var cells: [CGRect] = []
        var unit = 0.0
        var zone = 0
        var hole: Int?
        var source: Int?

        func local(_ pointer: CGPoint) -> CGPoint? {
            guard !frame.isNull, unit > 0 else { return nil }
            return CGPoint(x: Double(pointer.x - frame.minX) / unit, y: Double(pointer.y - frame.minY) / unit)
        }

        func item(at pointer: CGPoint) -> Int? {
            local(pointer).flatMap(item(sheet:))
        }

        func item(sheet point: CGPoint) -> Int? {
            picks.last { $0.contains(point) }.flatMap { Kitchen.slot($0.id, prefix: PlanEngine.prefix(zone))?.item }
        }

        func aim(_ pointer: CGPoint) -> DrawsSpot? {
            guard let point = local(pointer) else { return nil }
            let others = bands(around: point).filter { $0.key != hole }
            guard let near = others.min(by: { abs($0.value.midX - point.x) < abs($1.value.midX - point.x) }) else { return spot(0) }
            return spot(kept(near.key) + (point.x > near.value.midX ? 1 : 0))
        }

        func holeFrame() -> CGRect? {
            guard let hole, !frame.isNull, let band = bands(around: nil)[hole] else { return nil }
            return CGRect(x: frame.minX + band.minX * unit, y: frame.minY + band.minY * unit, width: band.width * unit, height: band.height * unit)
        }

        private func bands(around point: CGPoint?) -> [Int: CGRect] {
            let cell = point.flatMap { point in cells.first { $0.contains(point) } }
            var bands: [Int: CGRect] = [:]
            for pick in picks {
                guard let item = Kitchen.slot(pick.id, prefix: PlanEngine.prefix(zone))?.item else { continue }
                let box = pick.polygon.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
                if let cell, !cell.contains(CGPoint(x: box.midX, y: box.midY)) { continue }
                bands[item] = (bands[item] ?? .null).union(box)
            }
            return bands
        }

        private func kept(_ index: Int) -> Int {
            hole.map { index > $0 ? index - 1 : index } ?? index
        }

        private func spot(_ gap: Int) -> DrawsSpot {
            DrawsSpot(zone: zone, gap: source.map { gap >= $0 ? gap + 1 : gap } ?? gap)
        }
    }

    private var key: String { "plan." + String(zone) }

    var body: some View {
        SheetDrawing(sheet: sheet, unit: unit, pick: pick)
            .overlay {
                RightClickOverlay(local: { screen, point in
                    guard unit > 0, let item = spot.item(sheet: CGPoint(x: Double(point.x) / unit, y: Double(point.y) / unit)) else { return }
                    if zone != draws.selectedZone { draws.selectZone(zone) }
                    CabinetMenu.show(draws, at: item, point: screen, appearance: appearance)
                })
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                spot.frame = frame
                drag.landings[key] = DrawsLanding(frame: frame, aim: { [spot] pointer in spot.aim(pointer) }, hole: { [spot] in spot.holeFrame() })
            }
            .onChange(of: sheet.picks, initial: true) { _, picks in spot.picks = picks }
            .onChange(of: cells, initial: true) { _, cells in spot.cells = cells }
            .onChange(of: unit, initial: true) { _, unit in spot.unit = unit }
            .onChange(of: zone, initial: true) { _, zone in spot.zone = zone }
            .onChange(of: drag.shown(zone: zone, in: draws)?.hole, initial: true) { _, hole in
                spot.hole = hole
                spot.source = drag.load?.source(in: zone)
            }
            .onDisappear { drag.landings[key] = nil }
            .simultaneousGesture(DragGesture(minimumDistance: CGFloat(Tokens.Size.dragStart), coordinateSpace: .global)
                .onChanged { value in
                    if drag.phase == .idle {
                        drag.appearance = appearance
                        guard let item = spot.item(at: value.startLocation), let token = draws.token(zone: zone, at: item) else { return }
                        let segments = draws.zones.indices.contains(zone) ? draws.zones[zone].parsed : []
                        let name = segments.indices.contains(item) ? draws.cabinet(segments[item])?.name ?? token : token
                        guard drag.lift(.placed(zone: zone, index: item, token: token, name: name), at: value.startLocation) else { return }
                    }
                    guard drag.phase == .floating, case .placed(let from, _, _, _)? = drag.load, from == zone else { return }
                    drag.follow(value.location)
                }
                .onEnded { _ in
                    drag.release()
                    guard case .placed(let from, _, _, _)? = drag.load, from == zone else { return }
                    drag.drop(into: draws)
                })
    }
}

/// The company logo of the plan head, read from disk once per path instead of on every drawing.
@MainActor
enum SheetLogo {
    private static var images: [String: NSImage] = [:]

    static func image(_ path: String) -> NSImage? {
        guard !path.isEmpty else { return nil }
        if let image = images[path] { return image }
        let image = NSImage(contentsOfFile: path)
        images[path] = image
        return image
    }
}
