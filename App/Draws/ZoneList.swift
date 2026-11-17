import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct ZoneList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let zones = draws.zones
        ForEach(Array(zones.enumerated()), id: \.element.id) { index, zone in
            LaneRow(letters: String(index + 1), label: Text(verbatim: DrawsText.zone(zone, at: index, appearance)),
                    selected: index == draws.selectedZone, menu: { menu(index, count: zones.count) }) {
                draws.selectZone(index)
            }
        }
    }

    private func menu(_ index: Int, count: Int) -> [MenuEntry] {
        var entries: [MenuEntry] = [.row(MenuItem(id: "zone.add", label: appearance.text("draws.zone.add")) { draws.addZone() })]
        if count > 1 {
            entries.append(.row(MenuItem(id: "zone.remove", label: appearance.text("draws.zone.remove"), danger: true) {
                draws.removeZone(index)
            }))
        }
        return entries
    }
}

struct SegmentList: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        let segments = draws.segments
        if !segments.isEmpty {
            let zone = draws.zone
            SectionHead(text: appearance.text("draws.segments"))
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                let fits = zone?.compartments(at: index) ?? []
                let kind = fits.isEmpty ? DrawsText.kind(segment, appearance) : fits.map { DrawsText.fit($0, appearance) }.joined(separator: ", ")
                let selected = index == draws.selectedSegment
                LaneRow(letters: String(index + 1), label: Text(verbatim: kind), selected: selected,
                        count: appearance.format("draws.value.mm", Format.number(segment.width)),
                        countTone: selected ? \.onInverseSecondary : \.inkTertiary) {
                    draws.selectSegment(index)
                }
            }
        }
    }
}
