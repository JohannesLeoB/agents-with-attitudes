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

@MainActor
public protocol SummaryPort: AnyObject {
    func summary(for scope: ConversationScope) throws -> ConversationSummary?
    func save(_ summary: ConversationSummary) throws
}

@MainActor
public protocol ToolAuditPort: AnyObject {
    func log(integrationID: String, actorUserID: String, action: IntegrationAction, errorMessage: String?, summary: String)
}

public protocol HttpPort: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
    func lines(for request: URLRequest) async throws -> (AsyncThrowingStream<String, any Error>, URLResponse)
}

public protocol KeyPort: Sendable {
    func claudeKey() async -> ClaudeKey?
}

public protocol UsagePort: Sendable {
    func book(_ usage: TokenUsage, model: String, at date: Date)
    func totals(from start: Date) -> UsageTotals
    func price(_ kind: UsagePrice) -> String
    func setPrice(_ text: String, for kind: UsagePrice)
    func reset()
}

public protocol AttachmentPort: Sendable {
    func save(_ url: URL) async throws -> AttachmentRef
    func save(_ file: Attachment) throws -> AttachmentRef
    func sweep(keeping paths: Set<String>)
}
