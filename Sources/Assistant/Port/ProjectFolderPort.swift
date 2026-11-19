import Foundation

public protocol ProjectFolderPort: Sendable {
    func roles() async -> [String]
    func place(_ data: Data, named name: String, role: String, project: String) async throws -> String
}
