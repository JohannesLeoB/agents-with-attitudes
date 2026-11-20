import Foundation

@MainActor
public protocol ThreadPort: AnyObject {
    var conversations: [Conversation] { get }
    var unreadable: Int { get }
    func load()
    func start(_ conversation: Conversation) throws
    func change(_ id: UUID, _ edit: (inout Conversation) -> Void) throws
    func discard(_ id: UUID) throws -> URL?
    func restore(_ conversation: Conversation, from trashed: URL?) throws
}
