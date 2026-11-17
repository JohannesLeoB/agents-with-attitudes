import Chrome
import Design
import Stash
import SwiftUI

struct QuantityStepper: View {
    @Binding var value: Int
    var range: ClosedRange<Int> = 1...1_000_000_000

    var body: some View {
        HStack(spacing: 4) {
            Text(StashText.grouped(value)).font(.face(Tokens.TextSize.body)).monospacedDigit().lineLimit(1)
                .frame(minWidth: 36, alignment: .trailing)
            Stepper("Menge", value: $value, in: range).labelsHidden()
        }
        .fixedSize()
        .layoutPriority(1)
    }
}
