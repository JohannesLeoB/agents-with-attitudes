import Foundation

public protocol TodosPort: Sendable {
    func all() async throws -> [Todo]
    func scoped(to projectID: String?) async throws -> [Todo]
    @discardableResult
    func create(_ title: String, dueDate: Date?, projectID: String?, alarmActive: Bool, now: Date) async throws -> Todo
    @discardableResult
    func setDone(matching query: String, done: Bool, scopedTo projectID: String?, now: Date) async throws -> Todo?
    @discardableResult
    func delete(matching query: String, scopedTo projectID: String?) async throws -> Todo?
}

extension TodosPort {
    @discardableResult
    func create(_ title: String, dueDate: Date?, projectID: String?, alarmActive: Bool) async throws -> Todo {
        try await create(title, dueDate: dueDate, projectID: projectID, alarmActive: alarmActive, now: Date())
    }

    @discardableResult
    func setDone(matching query: String, done: Bool, scopedTo projectID: String?) async throws -> Todo? {
        try await setDone(matching: query, done: done, scopedTo: projectID, now: Date())
    }
}
