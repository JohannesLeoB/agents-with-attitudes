import Design
import Shell
import SwiftUI

public struct LaneTools: View {
    @Environment(\.appearance) private var appearance
    let desk: DeskState
    let lane: LaneKind
    let name: String
    let grows: Bool

    public init(desk: DeskState, lane: LaneKind, name: String, grows: Bool = true) {
        self.desk = desk
        self.lane = lane
        self.name = name
        self.grows = grows
    }

    public var body: some View {
        let open = desk.widths.all.filter { $0 > desk.measure.foldedWidth }.count
        HeadTools {
            if lane == .center && grows {
                let maxed = desk.laneMode(desk.currentID).maximized == .center
                SymbolButton(help: maxed ? appearance.string("lane.shrink") : appearance.format("lane.grow.named", name),
                             glyph: maxed ? .shrink : .expand) { desk.toggleMaximize(.center) }
            }
            if open > 1 {
                SymbolButton(help: appearance.format("lane.fold.named", name), glyph: .minus) { desk.toggleFold(lane) }
            }
        }
    }
}
