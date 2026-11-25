import Foundation

@MainActor
public protocol SummaryPort: AnyObject {
    func summary(for scope: ConversationScope) throws -> ConversationSummary?
    func save(_ summary: ConversationSummary) throws
}
