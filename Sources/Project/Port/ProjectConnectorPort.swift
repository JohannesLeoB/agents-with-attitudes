import Foundation

public protocol ProjectConnectorPort: Sendable {
    var id: String { get }
    var titleKey: String { get }
    func projects() async throws -> [Project]
    func contribution(to project: Project) async throws -> ProjectContribution
    func children(of node: ProjectNode) async throws -> [ProjectNode]
    func recent(in project: Project, limit: Int) async throws -> [ProjectNode]
    func proposal(for draft: ProjectDraft, among projects: [Project]) throws -> ProjectProposal
    func create(_ draft: ProjectDraft, among projects: [Project]) async throws -> Project
    func add(folder path: String, in project: Project) async throws
    func place(_ file: URL, as role: ProjectRole, in project: Project) async throws -> URL
}
