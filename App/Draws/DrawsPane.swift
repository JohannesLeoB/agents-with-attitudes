import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

@MainActor
struct DrawsPane: Pane {
    let draws: DrawsState
    let folders: FolderConnectorState
    let desk: DeskState
    let mail: (String, String, URL?) -> Bool
    let canMail: () -> Bool

    var toast: AnyView? { AnyView(DrawsToast(draws: draws)) }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.draws")
        case .center: .key(draws.editor.key)
        case .trailing: .key("app.draws.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(EditorLane(draws: draws, folders: folders, desk: desk))
        case .center: AnyView(CanvasLane(draws: draws, desk: desk, mail: mail, canMail: canMail))
        case .trailing: AnyView(InspectorLane(draws: draws, desk: desk))
        }
    }
}

struct DrawsToast: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let failure = draws.failure {
            ToastView(message: appearance.text(failure == .unwritable ? "draws.failure.unwritable" : failure.key), failed: true) {
                draws.dismissFailure()
            }
        }
    }
}
