import Core
import Design
import Shell
import SwiftUI

/// A count between − and +; the buttons stop at the ends of the range, VoiceOver steps it like a slider.
public struct CountStepper: View {
    @Environment(\.appearance) private var appearance
    @Binding var value: Int
    let range: ClosedRange<Int>
    let label: Text

    public init(value: Binding<Int>, in range: ClosedRange<Int> = 0...Int.max, label: Text) {
        _value = value
        self.range = range
        self.label = label
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            SymbolButton(help: appearance.string("chrome.count.less"), glyph: .minus, disabled: value <= range.lowerBound) { step(-1) }
            Text(verbatim: Format.number(value))
                .typeStyle(Tokens.TextStyle.body)
                .monospacedDigit()
                .lineLimit(1)
                .frame(minWidth: CGFloat(Tokens.Size.columnNumber), alignment: .center)
            SymbolButton(help: appearance.string("chrome.count.more"), glyph: .plus, disabled: value >= range.upperBound) { step(1) }
        }
        .fixedSize()
        .layoutPriority(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: Format.number(value)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    private func step(_ by: Int) {
        value = min(max(value + by, range.lowerBound), range.upperBound)
    }
}
