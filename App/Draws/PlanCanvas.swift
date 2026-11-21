import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

struct PlanCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag
    let surfaces: DrawsSurfaces
    @State private var dropping = false

    private var desk: SurfaceDesk { surfaces.plan }

    var body: some View {
        canvas
            .overlay {
                if dropping {
                    RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
                        .strokeBorder(appearance.color(\.focus), lineWidth: CGFloat(Tokens.Size.segmentStroke))
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
                Task { @MainActor in lay(await Self.drawings(providers)) }
                return true
            }
    }

    /// Dropped drawings: two lie on each other, one replaces the newer of the two on the table.
    private func lay(_ urls: [URL]) {
        if let pair = SheetOverlay.pair(urls) {
            draws.overlay = pair
        } else if let url = urls.first, draws.overlay != nil {
            draws.overlay?.newer = url
        }
    }

    static func drawings(_ providers: [NSItemProvider]) async -> [URL] {
        var found: [URL] = []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let url: URL? = await withCheckedContinuation { done in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url) }
            }
            if let url, let type = UTType(filenameExtension: url.pathExtension), OverlaySheet.types.contains(where: type.conforms) { found.append(url) }
        }
        return found
    }

    @ViewBuilder
    private var canvas: some View {
        if let overlay = draws.overlay {
            OverlayCanvas(draws: draws, overlay: overlay, desk: surfaces.overlay)
        } else if !draws.comparing, let variant = draws.current, draws.setup.sheet.drawable {
            DrawingSurface(frame: Bindable(desk).surface, turns: false) { frame in
                let corner = frame.view(CGPoint.zero)
                PlanSheet(draws: draws, variant: lifted(variant), unit: frame.scale, date: Date(), printed: false, drag: drag)
                    .offset(x: corner.x, y: corner.y)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                desk.size = size
                guard !desk.fitted, size.width > 0 else { return }
                desk.fitted = true
                desk.fit(Self.box(draws))
            }
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(characters: CharacterSet(charactersIn: "+=-01")) { press in
                guard press.modifiers.contains(.command) else { return .ignored }
                switch press.characters {
                case "0": desk.fit(Self.box(draws))
                case "1": desk.actual(Self.box(draws), scale: PlanEngine.pointsPerMillimetre)
                case "-": desk.zoom(by: 1 / Tokens.Scale.drawingButton)
                default: desk.zoom(by: Tokens.Scale.drawingButton)
                }
                return .handled
            }
        } else {
            DotCanvas {
                let inset = Tokens.Spacing.step24
                GeometryReader { proxy in
                    Group {
                        if draws.comparing {
                            compare(width: proxy.size.width - inset * 2, height: proxy.size.height - inset * 2)
                        } else {
                            empty("draws.plan.noSheet")
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
    }

    /// The plan sheet on the desk in millimetres.
    static func box(_ draws: DrawsState) -> CGRect {
        CGRect(x: 0, y: 0, width: draws.setup.sheet.width, height: draws.setup.sheet.height)
    }

    private func lifted(_ variant: Variant) -> Variant {
        var shown = variant
        for index in shown.zones.indices {
            if let lifted = drag.shown(zone: index, in: draws) { shown.zones[index] = lifted.zone }
        }
        return shown
    }

    private func empty(_ key: String) -> some View {
        ContentPlaceholder(kind: .empty, text: appearance.text(key), glyph: { EmptyView() }, action: { EmptyView() })
    }

    @ViewBuilder
    private func compare(width: Double, height: Double) -> some View {
        if let current = draws.current, let other = draws.compared {
            let gap = Tokens.Spacing.step24
            let side = max(0, (width - gap) / 2)
            let widest = Double(max(current.zones.map(\.total).max() ?? 0, other.zones.map(\.total).max() ?? 0))
            let factor = widest > 0 ? max(0, side - Tokens.Spacing.step16 * 2) / widest : 0
            ScrollView {
                HStack(alignment: .top, spacing: CGFloat(gap)) {
                    panel(other, factor: factor, marks: [:], width: side)
                    panel(current, factor: factor, marks: draws.isHidden(.differences) ? [:] : draws.changes, width: side)
                }
            }
            .scrollIndicators(.never)
            .frame(width: CGFloat(width), height: CGFloat(max(height, 0)))
        } else {
            empty("draws.compare.none")
        }
    }

    private func panel(_ variant: Variant, factor: Double, marks: [Int: ZoneChange], width: Double) -> some View {
        let stroke = Tokens.Size.segmentStroke
        let fine = Tokens.Size.hairline
        return VariantPanel(title: Text(verbatim: appearance.format("draws.variant.name", variant.letter)), stage: appearance.text(variant.stage.key),
                            meta: Text(verbatim: appearance.format("draws.value.mm", Format.number(variant.total))), width: width) {
            ForEach(Array(variant.zones.enumerated()), id: \.element.id) { index, zone in
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                    Text(verbatim: DrawsText.zone(zone, at: index, appearance))
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    if !zone.parsed.isEmpty, factor > 0 {
                        let widths = zone.parsed.map { Double($0.width) * factor }
                        let heights = PlanEngine.heights(zone, packs: draws.packs, library: draws.library())
                        PlanFront(widths: widths, faces: DrawsText.faces(zone, draws), worktop: heights.worktop * factor,
                                  cabinet: heights.cabinet * factor, plinth: heights.plinth * factor, stroke: stroke,
                                  fine: fine, marked: marks[index]?.segments ?? [])
                            .opacity(draws.isHidden(.view) ? Tokens.Opacity.canvasHidden : 1)
                        DimensionChain(widths: widths, labels: zone.parsed.map { Format.number($0.width) }, height: Tokens.Spacing.step16,
                                       stroke: fine, textSize: Tokens.TextSize.small)
                            .opacity(draws.isHidden(.dimensions) ? Tokens.Opacity.canvasHidden : 1)
                    }
                }
            }
        }
    }
}
