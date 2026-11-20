import Core
import Foundation
import Hub
import Storage

public protocol UsagePort: Sendable {
    func book(_ usage: TokenUsage, model: String, at date: Date)
    func totals(from start: Date) -> UsageTotals
    func price(_ kind: UsagePrice) -> String
    func setPrice(_ text: String, for kind: UsagePrice) throws
    func reset()
}
