import ClickUp
import Foundation
import Project

struct ClickUpTaskAdapter: ProjectTaskPort {
    let client: ClickUpClient

    var service: String { "clickup" }

    func lists() async throws -> [TaskListChoice] {
        try await client.lists().map { TaskListChoice(id: $0.id, name: $0.name, place: $0.place) }
    }

    func tasks(in list: String) async throws -> [ProjectTask] {
        try await client.tasks(listID: list).map {
            ProjectTask(id: $0.id, name: $0.name, status: $0.status, due: $0.dueDate, url: $0.url, milestone: $0.milestone)
        }
    }

    func statuses(of list: String) async throws -> [String] {
        try await client.statuses(listID: list)
    }

    func setStatus(_ status: String, of task: String) async throws {
        try await client.setStatus(taskID: task, status: status)
    }
}
