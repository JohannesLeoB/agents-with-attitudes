import Chrome
import Shell
import Stash
import SwiftUI

extension StashHost {
    func leading() -> AnyView { AnyView(StashLeading().environment(app).modelContainer(container)) }

    func center() -> AnyView { AnyView(StashCenter().environment(app).modelContainer(container)) }

    func trailing() -> AnyView { AnyView(StashTrailing().environment(app).modelContainer(container)) }

    func floating() -> AnyView { AnyView(FloatingTileView().environment(app).modelContainer(container)) }

    func toast() -> AnyView { AnyView(StashToast().environment(app)) }

    func marks(_ lane: LaneKind, height: Double) -> AnyView {
        AnyView(StashRail(lane: lane, height: height).environment(app).modelContainer(container))
    }
}
