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
        await MainActor.run {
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

    func fieldIDs() async -> [String] {
        await MainActor.run { form.form.sections.flatMap(\.fields).filter { $0.builtin == nil }.map(\.id) }
    }

    func roles() async -> [String] {
        ProjectRole.allCases.map(Self.wire)
    }

    func place(_ data: Data, named name: String, role: String, project: String) async throws -> String {
        guard let chosen = ProjectRole.allCases.first(where: { Self.wire($0) == role }) else {
            throw PortFailure.failed(text.text("projects.failure.noRoleFolder", []))
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let file = folder.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
        } catch {
            throw PortFailure.failed(text.text("projects.failure.unwritable", []))
        }
        do {
            let placed = try await state.place(file, as: chosen, into: project)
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
