import Chrome
import Design
import SwiftUI

struct FieldLineRow: View {
    let line: FieldLine

    var body: some View {
        FieldRow(label: line.label) {
            Text(verbatim: line.value)
                .designText(\.inkSecondary, size: Tokens.TextSize.body)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
            if let origin = line.origin {
                CertaintyDot(level: line.changed ? .likely : .sure, label: Text(verbatim: origin.joined(separator: " \u{00B7} ")))
            }
        }
    }
}
