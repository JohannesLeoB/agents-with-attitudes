import Design
import SwiftUI

public struct StatTile<Symbol: View>: View {
    @Environment(\.appearance) private var appearance
    let value: Text
    let label: Text
    let symbol: Symbol

    public init(value: Text, label: Text, @ViewBuilder symbol: () -> Symbol) {
        self.value = value
        self.label = label
        self.symbol = symbol()
    }

    public var body: some View {
        HStack(spacing: Raster.markGap) {
            Mark(tone: \.inkTertiary) { symbol }
            VStack(alignment: .leading, spacing: 0) {
                value
                    .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                    .monospacedDigit()
                    .lineLimit(1)
                label
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(Tokens.Count.statLabelLines)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, Raster.rowInset)
        .padding(.trailing, Raster.markEdge)
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        .frame(minHeight: Raster.head, alignment: .leading)
        .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
