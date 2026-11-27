import Assistant
import Foundation
import Project

final class ProjectListAdapter: ProjectListPort, ProjectFolderPort, @unchecked Sendable {
    let state: ProjectsState
    let form: ProjectFormState
    let text: any TextPort

    init(state: ProjectsState, form: ProjectFormState, text: any TextPort) {
        self.state = state
        self.form = form
        self.text = text
    }

    func projects() async -> [ProjectEntry] {
        await state.loadIfNeeded()
        return await MainActor.run {
            state.projects.map { project in
                ProjectEntry(projectNumber: project.number, title: project.title,
                             customerName: project.customer.isEmpty ? nil : project.customer,
                             phase: project.facts.phase.isEmpty ? nil : project.facts.phase, id: project.id)
            }
        }
    }

    func phases() async -> [String] {
        await MainActor.run { form.form.phases }
    }

    func fields() async -> [ProjectFieldEntry] {
        let fields = await MainActor.run { form.form.sections.flatMap(\.fields).filter { $0.builtin == nil } }
        return fields.map { ProjectFieldEntry(id: $0.id, name: $0.name ?? text.text($0.key, [])) }
    }

    func taskLists() async -> [ProjectTaskList] {
        await state.loadIfNeeded()
        return await MainActor.run {
            state.projects.compactMap { project in
                project.facts.link(ProjectLink.tasks).map { ProjectTaskList(projectID: project.id, projectNumber: project.number, title: project.title, listID: $0.id) }
            }
        }
    }

    func roles() async -> [String] {
        ProjectRole.allCases.map(Self.wire)
    }

    func place(_ data: Data, named name: String, role: String, project: String) async throws -> String {
        guard let chosen = ProjectRole.allCases.first(where: { Self.wire($0) == role }) else {
            throw PortFailure.failed(text.text("projects.failure.noRoleFolder", []))
        }
        await state.loadIfNeeded()
        do {
            let placed = try await state.place(data, named: name, as: chosen, into: project)
            return placed.lastPathComponent
        } catch let failure as ProjectFailure {
            throw PortFailure.failed(text.text(failure.key, []))
        }
    }

    static func wire(_ role: ProjectRole) -> String {
        role.rawValue.reduce(into: "") { name, letter in
            name += letter.isUppercase ? "_" + letter.lowercased() : String(letter)
        }
    }
}
