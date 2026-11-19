import Foundation

public protocol NotesPort: Sendable {
    func all() async throws -> [Note]
    func scoped(to projectID: String?) async throws -> [Note]
    @discardableResult
    func create(_ body: String, projectID: String?, now: Date) async throws -> Note
    @discardableResult
    func update(matching query: String, newBody: String, scopedTo projectID: String?, now: Date) async throws -> Note?
    @discardableResult
    func delete(matching query: String, scopedTo projectID: String?) async throws -> Note?
}

extension NotesPort {
    @discardableResult
    func create(_ body: String, projectID: String?) async throws -> Note {
        try await create(body, projectID: projectID, now: Date())
    }

    @discardableResult
    func update(matching query: String, newBody: String, scopedTo projectID: String?) async throws -> Note? {
        try await update(matching: query, newBody: newBody, scopedTo: projectID, now: Date())
    }
}
