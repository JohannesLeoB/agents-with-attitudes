import Design
import Shell
import SwiftUI

public struct LaneTools: View {
    @Environment(\.appearance) private var appearance
    let fold: LaneFold

    public init(fold: LaneFold) {
        self.fold = fold
    }

    public var body: some View {
        let desk = fold.desk, lane = fold.lane, name = fold.name
        let open = desk.widths.all.filter { $0 > desk.measure.foldedWidth }.count
        HeadTools {
            if lane == .center && fold.grows {
                let maxed = desk.laneMode(desk.currentID).maximized == .center
                SymbolButton(help: maxed ? appearance.string("chrome.lane.shrink") : appearance.format("chrome.lane.grow.named", name),
                             glyph: maxed ? .shrink : .expand) { desk.toggleMaximize(.center) }
            }
            if open > 1 {
                SymbolButton(help: appearance.format("chrome.lane.fold.named", name), glyph: .minus) { desk.toggleFold(lane) }
            }
        }
    }
}
