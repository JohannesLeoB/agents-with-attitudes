import Core
import Foundation
import Observation

public struct TaskStatusChange: Sendable, Equatable {
    public let project: String
    public let task: String
    public let before: String
    public let after: String
    public let at: Date
}

@MainActor
@Observable
public final class ProjectTasksState {
    public private(set) var tasks: [String: [ProjectTask]] = [:]
    public private(set) var statuses: [String: [String]] = [:]
    public private(set) var lists: [LinkChoice]?
    public private(set) var loading: Set<String> = []
    public private(set) var failed: Set<String> = []
    public private(set) var listsFailed = false
    public private(set) var changed: TaskStatusChange?
    public private(set) var changeFailed = false
    public var board = false
    @ObservationIgnored private let projects: ProjectsState
    @ObservationIgnored private let port: @MainActor () -> (any ProjectTaskPort)?

    public init(projects: ProjectsState, port: @escaping @MainActor () -> (any ProjectTaskPort)?) {
        self.projects = projects
        self.port = port
    }

    public var connected: Bool { port() != nil }

    public func link(of project: Project) -> ProjectLink? {
        project.facts.link(ProjectLink.tasks)
    }

    public func load(_ project: Project) async {
        guard let port = port(), let link = link(of: project) else { return }
        loading.insert(project.id)
        defer { loading.remove(project.id) }
        do {
            let found = try await port.tasks(in: link.id)
            tasks[project.id] = found
            if statuses[link.id] == nil { statuses[link.id] = try await port.statuses(of: link.id) }
            failed.remove(project.id)
        } catch {
            Log.failure("ProjectTasksUnloaded", detail: String(describing: error))
            failed.insert(project.id)
        }
    }

    public func loadLists() async {
        guard let port = port(), lists == nil else { return }
        do {
            lists = try await port.lists()
            listsFailed = false
        } catch {
            Log.failure("ProjectTaskListsUnloaded", detail: String(describing: error))
            listsFailed = true
        }
    }

    public func choose(_ list: LinkChoice, for project: Project) async {
        guard let port = port() else { return }
        let link = ProjectLink(service: port.service, kind: ProjectLink.tasks, id: list.id, name: list.name, origin: "chosen",
                               chosen: Format.isoString(Date()))
        let saved = await projects.change(project.id) { facts in
            facts.links.removeAll { $0.kind == ProjectLink.tasks }
            facts.links.append(link)
        }
        guard saved, let current = projects.project(project.id) else { return }
        await load(current)
    }

    public func setStatus(_ status: String, of task: ProjectTask, in project: Project) async {
        guard task.status != status else { return }
        let change = TaskStatusChange(project: project.id, task: task.id, before: task.status, after: status, at: Date())
        guard await apply(status, to: task.id, in: project.id) else { return }
        changed = change
    }

    public func undo() async {
        guard let change = changed else { return }
        changed = nil
        _ = await apply(change.before, to: change.task, in: change.project)
    }

    public func dismissChange() {
        changed = nil
        changeFailed = false
    }

    private func apply(_ status: String, to task: String, in project: String) async -> Bool {
        guard let port = port(), let index = tasks[project]?.firstIndex(where: { $0.id == task }) else { return false }
        let before = tasks[project]?[index].status ?? ""
        tasks[project]?[index].status = status
        do {
            try await port.setStatus(status, of: task)
            changeFailed = false
            return true
        } catch {
            Log.failure("ProjectTaskStatusUnchanged", detail: String(describing: error))
            if let again = tasks[project]?.firstIndex(where: { $0.id == task }) { tasks[project]?[again].status = before }
            changeFailed = true
            return false
        }
    }
}
