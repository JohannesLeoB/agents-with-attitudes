import Chrome
import Design
import SwiftUI

struct ArrangementRow: View {
    @Environment(\.appearance) private var appearance
    let choices: [Int]
    let columns: Int
    let pick: (Int) -> Void

    var body: some View {
        FieldRow(label: appearance.text("draws.board.arrangement"), line: false) {
            SegmentedControl(options: choices.map { SegmentOption(id: $0, label: label($0)) }, selection: Binding(get: { columns }, set: pick))
                .fixedSize()
        }
    }

    private func label(_ columns: Int) -> Text {
        columns == 0 ? appearance.text("draws.board.collage") : Text(verbatim: appearance.format("draws.board.grid", String(columns)))
    }
}
