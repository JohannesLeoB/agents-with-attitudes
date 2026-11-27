import Foundation

public protocol ProjectListPort: Sendable {
    func projects() async -> [ProjectEntry]
    func phases() async -> [String]
    func fields() async -> [ProjectFieldEntry]
    func taskLists() async -> [ProjectTaskList]
}
