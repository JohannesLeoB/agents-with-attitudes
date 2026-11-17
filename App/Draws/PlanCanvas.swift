import Chrome
import Core
import Design
import Draws
import SwiftUI

struct PlanCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let inset = Tokens.Spacing.step24
        GeometryReader { proxy in
            Group {
                if draws.planMode == .compare {
                    compare(width: proxy.size.width - inset * 2, height: proxy.size.height - inset * 2)
                } else if let edition = draws.current, draws.setup.sheet.drawable {
                    let sheet = draws.setup.sheet
                    let unit = min((proxy.size.width - inset * 2) / sheet.width, (proxy.size.height - inset * 2) / sheet.height)
                    PlanSheet(draws: draws, edition: edition, unit: max(unit, 0), date: Date(), printed: false)
                } else {
                    empty("draws.plan.noSheet")
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func empty(_ key: String) -> some View {
        Text(verbatim: appearance.string(key))
            .designText(\.inkTertiary, size: Tokens.TextSize.body)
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

    private func panel(_ edition: Edition, factor: Double, marks: [Int: Set<Int>], width: Double) -> some View {
        let elevation = draws.setup.elevation
        let stroke = Tokens.Size.segmentStroke
        let fine = Tokens.Size.hairline
        return VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step16)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Text(verbatim: appearance.format("draws.edition.name", edition.letter))
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                StageChip(label: appearance.text(edition.stage.key))
                Spacer(minLength: 0)
                Text(verbatim: appearance.format("draws.value.mm", Format.number(edition.total)))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
            }
            ForEach(Array(edition.zones.enumerated()), id: \.element.id) { index, zone in
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                    Text(verbatim: DrawsText.zone(zone, at: index, appearance))
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    if !zone.parsed.isEmpty, factor > 0 {
                        let widths = zone.parsed.map { Double($0.width) * factor }
                        PlanFront(widths: widths, faces: DrawsText.faces(zone), worktop: Double(elevation.worktop) * factor,
                                  carcass: Double(elevation.carcass) * factor, plinth: Double(elevation.plinth) * factor, stroke: stroke,
                                  fine: fine, marked: marks[index] ?? [])
                            .opacity(draws.isHidden(.view) ? Tokens.Opacity.canvasHidden : 1)
                        DimensionChain(widths: widths, labels: zone.parsed.map { Format.number($0.width) }, height: Tokens.Spacing.step16,
                                       stroke: fine, textSize: Tokens.TextSize.small)
                            .opacity(draws.isHidden(.dimensions) ? Tokens.Opacity.canvasHidden : 1)
                    }
                }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step16))
        .frame(width: CGFloat(width), alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(\.sheet)))
    }
}
