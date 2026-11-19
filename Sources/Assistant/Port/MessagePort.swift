import Core
import Foundation
import Hub
import Storage

@MainActor
public protocol MessagePort: AnyObject {
    func messages(for scope: ConversationScope) -> [Message]
    func loadIfNeeded(_ scope: ConversationScope) throws
    func append(_ message: Message, to scope: ConversationScope) throws
    func remove(_ ids: Set<UUID>, from scope: ConversationScope) throws
    func clear(_ scope: ConversationScope) throws
    func attachmentPaths() throws -> Set<String>
    func updateStreamingText(id: UUID, text: String, in scope: ConversationScope)
    func updateStreamingActivities(id: UUID, activities: [ContentBlock], in scope: ConversationScope)
    func updateAssistantTurn(id: UUID, blocks: [ContentBlock], status: TurnStatus, in scope: ConversationScope) throws
}
