import Foundation

@MainActor
public protocol ConversationCardsPort: AnyObject, Sendable {
    func blocks(in conversation: UUID) -> [ContentBlock]
}
