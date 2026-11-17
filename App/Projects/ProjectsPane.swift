import Chrome
import Project
import Shell
import SwiftUI

@MainActor
struct ProjectsPane: Pane {
    let projects: ProjectsState
    let folders: FolderConnectorState
    let reveal: () -> Void
    let openSettings: () -> Void

    var toast: AnyView? { AnyView(ProjectsToast(projects: projects)) }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.projects")
        case .center: .key("app.projects.lane.center")
        case .trailing: projects.selected.map { .verbatim($0.id) } ?? .key("app.projects.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(ProjectFilterLane(projects: projects, folders: folders, openSettings: openSettings))
        case .center: AnyView(ProjectGridLane(projects: projects, folders: folders, reveal: reveal, openSettings: openSettings))
        case .trailing: AnyView(ProjectDetailLane(projects: projects))
        }
    }
}

struct ProjectsToast: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState

    var body: some View {
        if let failure = projects.failure {
            ToastView(message: appearance.text(failure.key), failed: true, onDismiss: { projects.dismissFailure() })
        }
    }
}
