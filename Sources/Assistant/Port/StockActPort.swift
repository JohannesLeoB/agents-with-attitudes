import Foundation

public protocol StockActPort: Sendable {
    func perform(_ change: StockChange) async -> ProposalOutcome
}
