import Foundation

public struct ProposeProjectChangeTool: ToolPort {
    private let projects: any ProjectListPort
    private let text: any TextPort

    public init(projects: any ProjectListPort, text: any TextPort) {
        self.projects = projects
        self.text = text
    }

    public var name: String { "propose_project_change" }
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
        let known = await projects.fieldIDs()
        var fields: [String: String] = [:]
        for (key, value) in ChangeStockTool.fields(in: input.text("fields")) {
            guard let id = known.first(where: { $0.lowercased() == key }) else {
                return .failure("assistant.project.change.badField", key, known.joined(separator: ", "))
            }
            fields[id] = value
        }
        let note = input.values["note"].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard phase != nil || fields.isEmpty == false || note != nil else { return .failure("assistant.project.change.nothing") }
        let change = ProjectChange(project: entry.id, projectName: entry.title, phase: phase, fields: fields, note: note)
        let title = title(change)
        return ToolResult(.make("assistant.project.change.waiting", title),
                          cards: [.proposal(Proposal(action: .projectChange(change), title: title, detail: entry.projectNumber))])
    }

    func title(_ change: ProjectChange) -> String {
        var parts: [String] = []
        if let phase = change.phase { parts.append(text.text("assistant.project.change.phase", [phase])) }
        parts += change.fields.keys.sorted().map { "\($0) \u{2192} \(change.fields[$0] ?? "")" }
        if let note = change.note {
            parts.append(note.isEmpty ? text.text("assistant.project.change.noteCleared", []) : text.text("assistant.project.change.note", [note]))
        }
        return "\(change.projectName): " + parts.joined(separator: ", ")
    }
}

public struct ProposeCartItemTool: ToolPort {
    private let projects: any ProjectListPort
    private let stock: any StockDetailPort

    public init(projects: any ProjectListPort, stock: any StockDetailPort) {
        self.projects = projects
        self.stock = stock
    }

    public var name: String { "propose_cart_item" }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("project", required: true), ToolParameter("position", kind: .integer, required: true),
         ToolParameter("quantity", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project")
        let pick = ProjectPickEngine.pick(query, focused: scope.projectID, in: await projects.projects())
        guard case .one(let entry) = pick else { return ProjectPickEngine.failure(pick, query: query) ?? .failure("assistant.projects.none") }
        guard let position = input.integer("position") else { return .failure("assistant.stock.item.noPosition") }
        guard let detail = await stock.detail(position: position) else { return .failure("assistant.stock.item.notFound", String(position)) }
        guard let place = await stock.place() else { return .failure("assistant.cart.noStash") }
        let quantity = max(input.integer("quantity") ?? 1, 1)
        let item = CartPlacement(project: entry.id, projectName: entry.title, place: place, position: position, name: detail.name,
                                 quantity: quantity)
        let title = "\(quantity)\u{00D7} #\(position) \(detail.name)"
        return ToolResult(.make("assistant.cart.waiting", title, entry.title),
                          cards: [.proposal(Proposal(action: .cartItem(item), title: title, detail: entry.title))])
    }
}

public struct SaveToProjectFolderTool: ToolPort {
    private let projects: any ProjectListPort
    private let folders: any ProjectFolderPort
    private let files: ConversationFileStore

    public init(projects: any ProjectListPort, folders: any ProjectFolderPort, files: ConversationFileStore) {
        self.projects = projects
        self.folders = folders
        self.files = files
    }

    public var name: String { "save_to_project_folder" }
    public var access: ToolAccess { .write }
    public var privacy: PrivacyCategory { .projects }
    public var kit: ToolKit { .projects }
    public var parameters: [ToolParameter] {
        [ToolParameter("project", required: true), ToolParameter("file", required: true), ToolParameter("role", required: true),
         ToolParameter("name")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.text("project")
        let pick = ProjectPickEngine.pick(query, focused: scope.projectID, in: await projects.projects())
        guard case .one(let entry) = pick else { return ProjectPickEngine.failure(pick, query: query) ?? .failure("assistant.projects.none") }
        let role = input.text("role").lowercased()
        let roles = await folders.roles()
        guard roles.contains(role) else { return .failure("assistant.folder.badRole", role, roles.joined(separator: ", ")) }
        let picked: ConversationFileStore.Picked
        switch await files.pick(input.text("file"), in: scope.conversation, earth: scope.earth) {
        case .picked(let found): picked = found
        case .failed(let failure): return EarthFileText.failure(failure)
        }
        do {
            let placed = try await folders.place(picked.data, named: input.optionalText("name") ?? picked.name, role: role, project: entry.id)
            return ToolResult(.make("assistant.folder.saved", placed, entry.title, role))
        } catch {
            return .failure("assistant.folder.failed", PortFailure.detail(of: error))
        }
    }
}
