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
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
            SectionMark(label: appearance.text("draws.zones"), detail: Text(verbatim: Format.number(zones.count)))
            ForEach(Array(zones.enumerated()), id: \.element.id) { index, zone in
                LaneRow(path: nil, label: Text(verbatim: DrawsText.zone(zone, at: index, appearance)), selected: index == draws.selectedZone,
                        count: DrawsText.zoneMeta(zone, appearance)) {
                    draws.selectZone(index)
                }
            }
            .padding(.horizontal, -CGFloat(Tokens.Spacing.step8))
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text("draws.zone.add"), kind: .quiet, size: .compact) {
                    draws.addZone()
                } glyph: {
                    Glyph(.plus)
                }
                TextButton(label: appearance.text("draws.zone.remove"), kind: .plain, size: .compact, disabled: zones.count <= 1) {
                    draws.removeZone(draws.selectedZone)
                }
                .help(appearance.text("draws.zone.remove.help"))
            }
            .padding(.top, CGFloat(Tokens.Spacing.step6))
        }
    }
}
