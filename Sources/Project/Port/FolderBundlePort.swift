import Foundation

public protocol FolderBundlePort: ProjectConnectorPort {
    func folder(of project: Project) async throws -> URL
    func children(of node: ProjectNode) async throws -> [ProjectNode]
    func recent(in project: Project, limit: Int) async throws -> [ProjectNode]
    func proposal(for draft: ProjectDraft, among projects: [Project]) throws -> ProjectProposal
    func create(_ draft: ProjectDraft, among projects: [Project]) async throws -> Project
    func promote(_ lead: Project, year: Int, among projects: [Project]) async throws -> Project
    func add(folder path: String, in project: Project) async throws
    func place(_ file: URL, as role: ProjectRole, in project: Project) async throws -> URL
    func place(_ data: Data, named name: String, as role: ProjectRole, in project: Project) async throws -> URL
    func entries(at path: String, in project: Project) async throws -> [ProjectNode]
    func read(_ path: String, in project: Project) async throws -> Data?
    func write(_ data: Data, to path: String, in project: Project) async throws
    func download(_ path: String, in project: Project) async
    func downloadFacts(of project: Project) async
}
