import Chrome
import Core
import Design
import Draws
import SwiftUI

struct PlanCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag

    var body: some View {
        let inset = Tokens.Spacing.step24
        GeometryReader { proxy in
            Group {
                if draws.comparing {
                    compare(width: proxy.size.width - inset * 2, height: proxy.size.height - inset * 2)
                } else if let variant = draws.current, draws.setup.sheet.drawable {
                    let sheet = draws.setup.sheet
                    let unit = min((proxy.size.width - inset * 2) / sheet.width, (proxy.size.height - inset * 2) / sheet.height)
                    PlanSheet(draws: draws, variant: lifted(variant), unit: max(unit, 0), date: Date(), printed: false, drag: drag)
                } else {
                    empty("draws.plan.noSheet")
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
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
