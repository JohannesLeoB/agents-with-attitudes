import Chrome
import Design
import Stash
import SwiftUI

struct OptionalNumberField: View {
    let labelKey: String
    let unit: String
    @Binding var value: Double?
    @State private var text = ""

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            ValueField(text: $text, labelKey: labelKey) { value = NumberText.parse(text) }
            Text(verbatim: unit).designText(\.inkTertiary)
        }
        .onAppear { text = NumberText.format(value) }
        .onChange(of: value) { _, new in text = NumberText.format(new) }
    }
}
