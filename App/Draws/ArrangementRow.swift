import Chrome
import Design
import SwiftUI

struct ArrangementRow: View {
    @Environment(\.appearance) private var appearance
    let columns: Int
    let pick: (Int) -> Void

    private enum Kind: Hashable { case collage, grid }

    var body: some View {
        FieldRow(label: appearance.text("draws.board.arrangement"), line: false) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                SegmentedControl(options: [SegmentOption(id: Kind.collage, label: appearance.text("draws.board.collage")),
                                           SegmentOption(id: Kind.grid, label: appearance.text("draws.board.raster"))],
                                 selection: Binding(get: { columns == 0 ? .collage : .grid }, set: { pick($0 == .collage ? 0 : max(columns, 1)) }))
                    .fixedSize()
                if columns > 0 {
                    CountStepper(value: Binding(get: { columns }, set: pick), in: 1...Int.max, label: appearance.text("draws.board.columns"))
                }
            }
        }
    }
}
