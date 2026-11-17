import Shell
import Stash
import Chrome
import SwiftUI

@MainActor
struct StashPane: Pane {
    let shelf: StashShelf
    let areas: AreaBoard
    let openSettings: () -> Void
    let openConnections: () -> Void

    var badge: Int { shelf.alerts }

    var toast: AnyView? { shelf.current.toast() }

    func undo() -> Bool { shelf.current.undo() }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(shelf.current.marks(lane, height: height).id(shelf.dataset.id))
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .verbatim(shelf.dataset.name)
        case .center: .key("app.stash.lane.center")
        case .trailing: .key("app.stash.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        let host = shelf.current
        let id = shelf.dataset.id
        switch lane {
        case .leading:
            return AnyView(VStack(spacing: 0) {
                host.leading().id(id)
                DatasetDeck(shelf: shelf, areas: areas, openSettings: openSettings, openConnections: openConnections)
            })
        case .center: return AnyView(host.center().id(id))
        case .trailing: return AnyView(host.trailing().id(id))
        }
    }

    func floating() -> AnyView? {
        AnyView(shelf.current.floating().id(shelf.dataset.id))
    }
}
