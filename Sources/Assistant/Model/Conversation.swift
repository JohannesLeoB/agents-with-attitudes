import Core
import Foundation

public struct Conversation: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public let created: Date
    public var updated: Date
    public var pinned: Bool
    public var area: String
    public var audience: ConversationAudience
    var messages: [Message]

    init(id: UUID = UUID(), title: String, created: Date = Date(), pinned: Bool = false, area: String,
         audience: ConversationAudience, messages: [Message] = []) {
        self.id = id
        self.title = title
        self.created = created
        updated = created
        self.pinned = pinned
        self.area = area
        self.audience = audience
        self.messages = messages
    }

    static let titleLength = 60

    static func title(from question: String) -> String {
        let line = question.split(whereSeparator: \.isNewline).first.map(String.init) ?? question
        let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > titleLength else { return clean }
        return String(clean.prefix(titleLength)).trimmingCharacters(in: .whitespaces) + "\u{2026}"
    }

    public var preview: String {
        guard let last = messages.last(where: { $0.role == .assistant && $0.status == .complete }) ?? messages.last else { return "" }
        return ProseEngine.plain(last.text)
    }

    public var searchable: String {
        ([title, audience.name] + messages.map(\.text)).joined(separator: " ").lowercased()
    }

    public var isEmpty: Bool { messages.isEmpty }
}
