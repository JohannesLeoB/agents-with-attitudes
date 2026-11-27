import Assistant
import Chrome
import Draws
import Shell
import SwiftUI

struct DefectBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var found: [DrawsDefect]?

    var body: some View {
        LaneSection(id: "draws.inspector.defects", title: appearance.string("draws.defects"),
                    detail: found.map { Text(verbatim: String($0.count)) }) {
            if let found {
                if found.isEmpty {
                    BlockNote(text: appearance.text("draws.defects.none"))
                }
                ForEach(Array(found.enumerated()), id: \.offset) { _, defect in
                    TreeLine(level: 0, glyph: .alert, label: Text(verbatim: defect.text(TextStore())), faint: defect.zone == nil,
                             action: { jump(to: defect) }) { EmptyView() }
                }
            } else {
                ContentPlaceholder(loading: appearance.text("draws.defects.checking"))
            }
        }
        .task(id: draws.current) { found = DrawsDefects.find(draws) }
    }

    private func jump(to defect: DrawsDefect) {
        guard let zone = defect.zone, let variant = draws.current, let index = DrawsDefects.names(variant).firstIndex(of: zone) else { return }
        draws.selectZone(index)
    }
}
