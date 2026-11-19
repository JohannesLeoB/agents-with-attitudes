import Core
import Foundation
import Hub
import Storage

@MainActor
public protocol SummaryPort: AnyObject {
    func summary(for scope: ConversationScope) throws -> ConversationSummary?
    func save(_ summary: ConversationSummary) throws
}
