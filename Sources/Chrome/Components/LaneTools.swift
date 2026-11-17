import Design
import Shell
import SwiftUI

public struct LaneTools: View {
    @Environment(\.appearance) private var appearance
    let desk: DeskState
    let lane: LaneKind
    let name: String
    let grows: Bool
    let hover: SymbolHover

    public init(desk: DeskState, lane: LaneKind, name: String, grows: Bool = true, hover: SymbolHover = .ring) {
        self.desk = desk
        self.lane = lane
        self.name = name
        self.grows = grows
        self.hover = hover
    }

    public var body: some View {
        let open = desk.widths.all.filter { $0 > desk.measure.laneFolded }.count
        if lane == .center && grows {
            let maxed = desk.laneMode(desk.currentID).maximized == .center
            SymbolButton(help: maxed ? appearance.string("lane.shrink") : appearance.format("lane.grow.named", name),
                         glyph: maxed ? .shrink : .expand, hover: hover, pressed: false) { desk.toggleMaximize(.center) }
        }
        if open > 1 {
            SymbolButton(help: appearance.format("lane.fold.named", name), glyph: .minus, hover: hover, pressed: lane != .center) {
                desk.toggleFold(lane)
            }
        }
    }
}
