import Assistant
import Project

final class ProjectListAdapter: ProjectListPort, @unchecked Sendable {
    let state: ProjectsState

    init(state: ProjectsState) {
        self.state = state
    }

    func projects() async -> [ProjectEntry] {
        await MainActor.run {
            state.projects.map { project in
                ProjectEntry(projectNumber: project.number, title: project.title,
                             customerName: project.customer.isEmpty ? nil : project.customer,
                             phase: project.facts.phase.isEmpty ? nil : project.facts.phase)
            }
        }
    }
}
