import Foundation

public protocol ProposalPort: Sendable {
    func perform(_ proposal: Proposal) async -> ProposalOutcome
}
