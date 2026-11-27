import Assistant
import Chrome
import Core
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
    let cartLine: CartLineResolver
    let links: ProjectLinks

    var toast: AnyView? { AnyView(ProjectsToast(projects: projects, tasks: links.tasks, time: links.time)) }

    var brief: AreaBrief? {
        AreaBrief(role: "assistant.role.projects", kits: AreaBrief.projectKits)
    }

    var mention: Mention? {
        projects.selected.map { project in
            Mention(kind: .project, key: project.id, name: project.title, detail: project.number)
        }
    }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    var toastKey: String? { ProjectsToast.key(projects: projects, tasks: links.tasks, time: links.time) }

    var undoable: Bool { !failing && ProjectUndo.latest(projects: projects, tasks: links.tasks, time: links.time) != nil }

    private var failing: Bool {
        links.time.bookFailed || links.time.removeFailed || links.tasks.changeFailed || projects.failure != nil
    }

    func undo() -> Bool {
        guard !failing, let latest = ProjectUndo.latest(projects: projects, tasks: links.tasks, time: links.time) else { return false }
        Task {
            switch latest {
            case .time: await links.time.undo()
            case .phase: await projects.undoPhase()
            case .task: await links.tasks.undo()
            case .archive: await projects.undoArchive()
            }
        }
        return true
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("area.projects")
        case .center: projects.facet.map(PaneTitle.verbatim) ?? .key(projects.category.key)
        case .trailing: projects.selected.map { .verbatim($0.title) } ?? .key("area.projects.lane.trailing")
        }
    }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(ProjectRail(projects: projects, folders: folders, form: form, desk: desk, lane: lane, height: height, openSettings: openSettings))
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(ProjectFilterLane(projects: projects, folders: folders, form: form, desk: desk, reveal: reveal,
                                                 openSettings: openSettings))
        case .center: AnyView(ProjectGridLane(projects: projects, folders: folders, form: form, desk: desk, reveal: reveal,
                                              openSettings: openSettings))
        case .trailing: AnyView(ProjectDetailLane(projects: projects, form: form, desk: desk, cartLine: cartLine, links: links))
        }
    }
}

struct ProjectRail: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let form: ProjectFormState
    let desk: DeskState
    let lane: LaneKind
    let height: Double
    let openSettings: () -> Void

    var body: some View {
        LaneRail(marks: marks)
    }

    private var marks: [RailMark] {
        switch lane {
        case .leading:
            return ProjectCategory.allCases.map { category in
                RailMark(id: category.rawValue, face: .icon(ProjectFilterLane.glyph(category)), help: appearance.text(category.key),
                         selected: projects.category == category) {
                    projects.category = category
                    desk.unfold(.center)
                }
            } + [start].compactMap { $0 }
        case .center:
            let room = LaneRail.room(height: height)
            return projects.groups.flatMap(\.projects).prefix(room).map { project in
                RailMark(id: project.id, face: .text(Initials.from(project.title)), help: Text(verbatim: project.title),
                         selected: project.id == projects.selectedID) {
                    projects.select(project.id)
                    desk.unfold(.trailing)
                }
            }
        case .trailing:
            let open = projects.open.reversed().compactMap(mark)
            return open.isEmpty ? [start].compactMap { $0 } : open
        }
    }

    private var start: RailMark? {
        guard folders.connected else {
            return RailMark(id: "connect", face: .icon(.folder), help: appearance.text("projects.connect"), selected: false, accent: true) {
                openSettings()
            }
        }
        guard let first = form.form.starts.first else { return nil }
        return RailMark(id: "start", face: .icon(ProjectDeck.glyph(first)), help: appearance.text(first.key), selected: false, accent: true) {
            projects.start(first)
            desk.unfold(.trailing)
        }
    }

    private func mark(_ card: ProjectCard) -> RailMark? {
        switch card {
        case .create:
            guard let start = projects.creating else { return nil }
            return RailMark(id: card.id, face: .icon(ProjectDeck.glyph(start)), help: appearance.text(start.key), selected: projects.front == card) {
                projects.bring(card)
                desk.unfold(.trailing)
            }
        case .project(let id):
            guard let project = projects.project(id) else { return nil }
            return RailMark(id: card.id, face: .text(Initials.from(project.title)), help: Text(verbatim: project.title),
                            selected: projects.front == card) {
                projects.bring(card)
                desk.unfold(.trailing)
            }
        }
    }
}

struct ProjectsToast: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let tasks: ProjectTasksState
    let time: ProjectTimeState

    var body: some View {
        if time.bookFailed || time.removeFailed {
            ToastView(message: appearance.text(time.removeFailed ? "projects.time.removeFailed" : "projects.time.bookFailed"), failed: true,
                      onDismiss: { time.dismiss() })
        } else if tasks.changeFailed {
            ToastView(message: appearance.text("projects.tasks.changeFailed"), failed: true, onDismiss: { tasks.dismissChange() })
        } else if let failure = projects.failure {
            ToastView(message: appearance.text(failure.key), failed: true, onDismiss: { projects.dismissFailure() })
        } else {
            switch ProjectUndo.latest(projects: projects, tasks: tasks, time: time) {
            case .time:
                if let booked = time.booked {
                    undoable(Text(verbatim: appearance.format("projects.time.booked", ProjectTimeBlock.hours(booked.seconds))), id: booked.entry,
                             undo: { await time.undo() }, dismiss: { time.dismiss() })
                }
            case .task:
                if let change = tasks.changed {
                    undoable(Text(verbatim: appearance.format("projects.tasks.changed", change.after)), id: change.task + change.after,
                             undo: { await tasks.undo() }, dismiss: { tasks.dismissChange() })
                }
            case .phase:
                if let change = projects.phased {
                    undoable(change.after.isEmpty ? appearance.text("projects.phased.none") : Text(verbatim: appearance.format("projects.phased", change.after)),
                             id: change.project + change.after, undo: { await projects.undoPhase() }, dismiss: { projects.dismissPhase() })
                }
            case .archive:
                if let id = projects.archivedID {
                    undoable(appearance.text("projects.archived"), id: id, undo: { await projects.undoArchive() }, dismiss: { projects.dismissArchive() })
                }
            case nil:
                EmptyView()
            }
        }
    }

    static func key(projects: ProjectsState, tasks: ProjectTasksState, time: ProjectTimeState) -> String? {
        if time.bookFailed { return "time.failed" }
        if time.removeFailed { return "time.removeFailed" }
        if tasks.changeFailed { return "task.failed" }
        if let failure = projects.failure { return failure.key }
        switch ProjectUndo.latest(projects: projects, tasks: tasks, time: time) {
        case .time: return time.booked.map { "time." + $0.entry }
        case .task: return tasks.changed.map { "task." + $0.task + $0.after }
        case .phase: return projects.phased.map { "phase." + $0.project + $0.after }
        case .archive: return projects.archivedID.map { "archive." + $0 }
        case nil: return nil
        }
    }

    private func undoable(_ message: Text, id: String, undo: @escaping @MainActor () async -> Void, dismiss: @escaping () -> Void) -> some View {
        ToastView(message: message, undoLabel: appearance.text("shell.action.undo"), onUndo: { Task { await undo() } }, onDismiss: dismiss)
            .id(id)
    }
}

@MainActor
enum ProjectUndo {
    case time
    case phase
    case task
    case archive

    static func latest(projects: ProjectsState, tasks: ProjectTasksState, time: ProjectTimeState) -> ProjectUndo? {
        let open: [(ProjectUndo, Date)] = [
            time.booked.map { (.time, $0.at) },
            projects.phased.map { (.phase, $0.at) },
            tasks.changed.map { (.task, $0.at) },
            projects.archivedID.map { _ in (.archive, projects.archivedAt) },
        ].compactMap { $0 }
        return open.max { $0.1 < $1.1 }?.0
    }
}
