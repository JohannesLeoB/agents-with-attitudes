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
                    .designText(\.ink, Tokens.TextStyle.bodyEmphasis)
                    .monospacedDigit()
                    .lineLimit(1)
                label
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .lineLimit(Tokens.Count.statLabelLines)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, Raster.rowInset)
        .padding(.trailing, Raster.rowInset)
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
        .frame(maxWidth: .infinity, minHeight: Raster.head, alignment: .leading)
        .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
