import Chrome
import Core
import Design
import Stash
import SwiftUI

struct QuantityStepper: View {
    @Environment(\.appearance) private var appearance
    @Binding var value: Int
    var range: ClosedRange<Int> = StockSteps.lineRange

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            Text(verbatim: Format.number(value)).font(.face(Tokens.TextSize.body)).monospacedDigit().lineLimit(1)
                .frame(minWidth: CGFloat(Tokens.Size.columnNumber), alignment: .trailing)
            Stepper(appearance.string("stash.field.quantity"), value: $value, in: range).labelsHidden()
        }
        .fixedSize()
        .layoutPriority(1)
    }
}
