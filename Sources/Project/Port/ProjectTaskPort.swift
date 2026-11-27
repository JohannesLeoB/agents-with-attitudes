import Foundation

public protocol ProjectTaskPort: Sendable {
    var service: String { get }
    func lists() async throws -> [TaskListChoice]
    func tasks(in list: String) async throws -> [ProjectTask]
    func statuses(of list: String) async throws -> [String]
    func setStatus(_ status: String, of task: String) async throws
}
