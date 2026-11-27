import Assistant
import Shell
import Stash
import Chrome
import SwiftUI

@MainActor
struct StashPane: Pane {
    let shelf: DatasetShelf
    let areas: AreaBoard
    let openSettings: () -> Void
    let openDatasetSettings: (String) -> Void
    let openConnections: () -> Void

    var badge: Int { shelf.alerts }

    var brief: AreaBrief? { AreaBrief(role: "assistant.role.stash", name: shelf.dataset.name, kits: AreaBrief.stashKits) }

    var mention: Mention? { Mention(kind: .dataset, key: shelf.dataset.id, name: shelf.dataset.name) }

    var toast: AnyView? {
        guard let media = shelf.currentMedia else { return shelf.current.toast() }
        return AnyView(MediaToast(media: media))
    }

    var toastKey: String? {
        if let media = shelf.currentMedia { return media.failure == nil ? nil : "media." + String(media.failureSerial) }
        return shelf.current.app.toast == nil ? nil : String(shelf.current.app.toastSerial)
    }

    var undoable: Bool { shelf.currentMedia == nil && shelf.current.app.toastUndo != nil }

    func undo() -> Bool { shelf.currentMedia == nil ? shelf.current.undo() : false }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        if let media = shelf.currentMedia { return AnyView(MediaRail(media: media, lane: lane, height: height).id(shelf.dataset.id)) }
        return AnyView(shelf.current.marks(lane, height: height).id(shelf.dataset.id))
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .verbatim(shelf.dataset.name)
        case .center: .key("area.stash.lane.center")
        case .trailing: .key("area.stash.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        let id = shelf.dataset.id
        if let media = shelf.currentMedia {
            let reconnect: (URL) -> Void = { shelf.reconnect(id, folder: $0) }
            switch lane {
            case .leading:
                return AnyView(VStack(spacing: 0) {
                    MediaFolderLane(media: media, name: shelf.dataset.name, reconnect: reconnect, openSettings: { openDatasetSettings(id) }).id(id)
                    DatasetDeck(shelf: shelf, areas: areas, openSettings: openSettings, openConnections: openConnections)
                })
            case .center: return AnyView(MediaGridLane(media: media, reconnect: reconnect).id(id))
            case .trailing: return AnyView(MediaDetailLane(media: media).id(id))
            }
        }
        let host = shelf.current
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
        guard shelf.currentMedia == nil else { return nil }
        return AnyView(shelf.current.floating().id(shelf.dataset.id))
    }
}

struct MediaToast: View {
    @Environment(\.appearance) private var appearance
    let media: MediaFolderState

    var body: some View {
        if let failure = media.failure {
            let serial = media.failureSerial
            ToastView(message: appearance.text(failure.key), failed: true) {
                if media.failureSerial == serial { media.dismissFailure() }
            }
            .id(serial)
        }
    }
}
