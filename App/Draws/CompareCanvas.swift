import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

/// The comparison editor: two drawings laid on each other like tracing paper, or two variants side by side.
struct CompareCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let surfaces: DrawsSurfaces
    @State private var dropping = false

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

    @ViewBuilder
    private var canvas: some View {
        if let overlay = draws.overlay {
            OverlayCanvas(draws: draws, overlay: overlay, desk: surfaces.overlay)
                .overlay(alignment: .bottom) { OverlayPager(draws: draws) }
        } else {
            DotCanvas {
                let inset = Tokens.Spacing.step24
                GeometryReader { proxy in
                    compare(width: proxy.size.width - inset * 2, height: proxy.size.height - inset * 2)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
    }

    /// Dropped drawings: two lie on each other, one replaces the newer of the two on the table.
    private func lay(_ urls: [URL]) {
        if let pair = SheetOverlay.pair(urls) {
            draws.overlay = pair
        } else if let url = urls.first, draws.overlay != nil {
            draws.overlay?.newer = url
            draws.overlay?.comparison = nil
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

    private func empty(_ key: String) -> some View {
        ContentPlaceholder(kind: .empty, text: appearance.text(key), glyph: { EmptyView() }, action: {
            TextButton(label: appearance.text("draws.overlay.choose.short"), kind: .accent, pressed: false) {
                OverlaySheet.choose(draws, appearance)
            } glyph: { Glyph(.compare) }
        })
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
                    panel(current, factor: factor, marks: draws.isHidden(.compareFindings) ? [:] : draws.changes, width: side)
                }
            }
            .scrollIndicators(.never)
            .frame(width: CGFloat(width), height: CGFloat(max(height, 0)))
        } else {
            empty("draws.overlay.empty")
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
                            .opacity(draws.isHidden(.compareNewer) ? Tokens.Opacity.canvasHidden : 1)
                        DimensionChain(widths: widths, labels: zone.parsed.map { Format.number($0.width) }, height: Tokens.Spacing.step16,
                                       stroke: fine, textSize: Tokens.TextSize.small)
                    }
                }
            }
        }
    }
}
