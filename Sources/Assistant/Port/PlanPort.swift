import Foundation

@MainActor
public protocol PlanPort: AnyObject, Sendable {
    func plan(for conversation: UUID) -> [PlanStep]
    func setPlan(_ steps: [PlanStep], for conversation: UUID) throws
}
