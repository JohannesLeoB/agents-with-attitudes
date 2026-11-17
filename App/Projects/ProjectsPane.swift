import Chrome
import Project
import Shell
import SwiftUI

@MainActor
struct ProjectsPane: Pane {
    let projects: ProjectsState
    let folders: FolderConnectorState
    let form: ProjectFormState
    let desk: DeskState
    let reveal: () -> Void
    let openSettings: () -> Void

    var toast: AnyView? { AnyView(ProjectsToast(projects: projects)) }

    func ownsHead(_ lane: LaneKind) -> Bool { lane != .leading }

    func undo() -> Bool {
        guard projects.archivedID != nil else { return false }
        Task { await projects.undoArchive() }
        return true
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.projects")
        case .center: .key(projects.category.key)
        case .trailing: projects.selected.map { .verbatim($0.title) } ?? .key("app.projects.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(ProjectFilterLane(projects: projects, folders: folders, form: form, reveal: reveal, openSettings: openSettings))
        case .center: AnyView(ProjectGridLane(projects: projects, folders: folders, form: form, desk: desk, reveal: reveal,
                                              openSettings: openSettings))
        case .trailing: AnyView(ProjectDetailLane(projects: projects, form: form, desk: desk))
        }
    }
}

struct ProjectsToast: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState

    var body: some View {
        if let failure = projects.failure {
            ToastView(message: appearance.text(failure.key), failed: true, onDismiss: { projects.dismissFailure() })
        } else if let id = projects.archivedID {
            ToastView(message: appearance.text("projects.archived"), undoLabel: appearance.text("projects.undo"),
                      onUndo: { Task { await projects.undoArchive() } }, onDismiss: { projects.dismissArchive() })
                .id(id)
        }
    }
}
