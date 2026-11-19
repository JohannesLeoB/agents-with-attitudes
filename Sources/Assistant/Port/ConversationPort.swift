import Core
import Foundation
import Hub
import Storage

public protocol ConversationPort: Sendable {
    func respond(_ request: ConversationRequest) async throws -> Reply
    func stream(_ request: ConversationRequest) -> AsyncThrowingStream<StreamPart, any Error>
    func compacts() async -> Bool
}

extension ConversationPort {
    public func compacts() async -> Bool { false }
}

public enum StreamPart: Sendable, Equatable {
    case text(String)
    case block(ContentBlock)
    case container(String)
    case stop(String)
    case usage(TokenUsage, model: String)
}
