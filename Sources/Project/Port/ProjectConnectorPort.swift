import Foundation

public protocol ProjectConnectorPort: Sendable {
    var connector: String { get }
    func projects() async throws -> [Project]
    func contribution(to project: Project) async throws -> ProjectContribution
    func write(_ facts: ProjectFacts, to project: Project) async throws
}
