import Foundation

public struct SaveToProjectFolderTool: ToolPort {
    private let projects: any ProjectListPort
    private let folders: any ProjectFolderPort
    private let files: ConversationFileStore

    public init(projects: any ProjectListPort, folders: any ProjectFolderPort, files: ConversationFileStore) {
        self.projects = projects
        self.folders = folders
        self.files = files
    }

    public static let toolName = "save_to_project_folder"

    public var name: String { Self.toolName }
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
