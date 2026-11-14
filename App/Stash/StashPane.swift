import Shell
import Stash
import Chrome
import SwiftUI

@MainActor
struct StashPane: Pane {
    let host: StashHost

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.stash.lane.leading")
        case .center: .key("app.stash.lane.center")
        case .trailing: .key("app.stash.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: host.leading()
        case .center: host.center()
        case .trailing: host.trailing()
        }
    }
}
