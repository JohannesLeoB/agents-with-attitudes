import Foundation

@MainActor
public protocol StepPort: AnyObject, Sendable {
    func steps(for conversation: UUID) -> [Step]
    func setSteps(_ steps: [Step], for conversation: UUID) throws
}
