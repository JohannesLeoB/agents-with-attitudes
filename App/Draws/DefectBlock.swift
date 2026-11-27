import Assistant
import Chrome
import Draws
import Shell
import SwiftUI

struct DefectBlock: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var found: [FoundDefect]?

    var body: some View {
        LaneSection(id: "draws.inspector.defects", title: appearance.string("draws.defects"),
                    detail: found.map { Text(verbatim: String($0.count)) }) {
            if let found {
                if found.isEmpty {
                    BlockNote(text: appearance.text("draws.defects.none"))
                }
                ForEach(Array(found.enumerated()), id: \.offset) { _, defect in
                    TreeLine(level: 0, glyph: .alert, label: Text(verbatim: line(defect)), faint: defect.row == nil,
                             action: { if let row = defect.row { draws.selectZone(row) } }) { EmptyView() }
                }
            } else {
                ContentPlaceholder(loading: appearance.text("draws.defects.checking"))
            }
        }
        .task(id: DefectInputs(variant: draws.current, layout: draws.layout, style: draws.style)) { found = DrawsDefects.shown(draws) }
    }

    private func line(_ found: FoundDefect) -> String {
        let parts = found.parts.joined(separator: appearance.string("draws.defects.and"))
        switch found.defect {
        case .pack(let name): return appearance.format("draws.defects.pack", name)
        case .noSheet: return appearance.string("draws.defects.noSheet")
        case .empty: return appearance.string("draws.defects.empty")
        case .failed(let zone, _): return appearance.format("draws.defects.failed", row(zone))
        case .misfit(let zone, let view): return appearance.format("draws.defects.misfit", row(zone), viewName(view))
        case .drawing(let zone, let note): return appearance.format("draws.defects.drawing", row(zone), note)
        case .overlap(let zone, _): return appearance.format("draws.defects.overlap", row(zone), parts)
        case .cycle(let zone, _): return appearance.format("draws.defects.cycle", row(zone), parts)
        }
    }

    private func row(_ zone: String) -> String {
        Int(zone).map { appearance.format("draws.defects.row", String($0)) } ?? zone
    }

    private func viewName(_ raw: String) -> String {
        guard let kind = ViewKind(rawValue: raw) else { return raw }
        switch kind {
        case .front, .back, .left, .right: return appearance.string("draws.layout.elevation")
        case .top: return appearance.string("draws.layout.plan")
        case .iso: return appearance.string("draws.layout.iso")
        case .perspective: return appearance.string("draws.layout.perspective")
        }
    }
}
