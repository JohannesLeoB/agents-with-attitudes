import Foundation

public struct ProposeProjectChangeTool: ToolPort {
    private let projects: any ProjectListPort
    private let text: any TextPort

    public init(projects: any ProjectListPort, text: any TextPort) {
        self.projects = projects
        self.text = text
    }

    public static let toolName = "propose_project_change"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("project", required: true), ToolParameter("phase"), ToolParameter("fields"), ToolParameter("note")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project")
        let pick = ProjectPickEngine.pick(query, focused: scope.projectID, in: await projects.projects())
        guard case .one(let entry) = pick else { return ProjectPickEngine.failure(pick, query: query) ?? .failure("assistant.projects.none") }
        let phase = input.optionalText("phase")
        if let phase {
            let phases = await projects.phases()
            guard phases.isEmpty || phases.contains(phase) else {
                return .failure("assistant.project.change.badPhase", phase, phases.joined(separator: ", "))
            }
        }
        let known = await projects.fields()
        var fields: [String: String] = [:]
        var names: [String: String] = [:]
        for (key, value) in ProposeStockChangeTool.fields(in: input.text("fields")) {
            guard let field = known.first(where: { $0.name.lowercased() == key }) ?? known.first(where: { $0.id.lowercased() == key }) else {
                return .failure("assistant.project.change.badField", key, known.map(\.name).joined(separator: ", "))
            }
            fields[field.id] = value
            names[field.id] = field.name
        }
        let note = input.values["note"].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard phase != nil || fields.isEmpty == false || note != nil else { return .failure("assistant.project.change.nothing") }
        let change = ProjectChange(project: entry.id, projectName: entry.title, phase: phase, fields: fields, note: note)
        let title = title(change, names: names)
        return ToolResult(.make("assistant.project.change.waiting", title),
                          cards: [.proposal(Proposal(action: .projectChange(change), title: title, detail: entry.projectNumber))])
    }

    func title(_ change: ProjectChange, names: [String: String]) -> String {
        var parts: [String] = []
        if let phase = change.phase { parts.append(text.text("assistant.project.change.phase", [phase])) }
        parts += change.fields.keys.sorted().map { "\(names[$0] ?? $0) \u{2192} \(change.fields[$0] ?? "")" }
        if let note = change.note {
            parts.append(note.isEmpty ? text.text("assistant.project.change.noteCleared", []) : text.text("assistant.project.change.note", [note]))
        }
        return "\(change.projectName): " + parts.joined(separator: ", ")
    }
}
