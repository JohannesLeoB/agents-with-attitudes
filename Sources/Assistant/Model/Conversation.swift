import Core
import Foundation

public struct Conversation: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public let created: Date
    public var updated: Date
    public var pinned: Bool
    public var area: String
    public var mentions: [Mention]
    var messages: [Message]
    public var steps: [Step]

    init(id: UUID = UUID(), title: String, created: Date = Date(), pinned: Bool = false, area: String,
         mentions: [Mention] = [], messages: [Message] = [], steps: [Step] = []) {
        self.id = id
        self.title = title
        self.created = created
        updated = created
        self.pinned = pinned
        self.area = area
        self.mentions = mentions
        self.messages = messages
        self.steps = steps
    }

    enum CodingKeys: String, CodingKey {
        case id, title, created, updated, pinned, area, mentions, messages
        case steps = "plan"
    }

    private enum EarlierKeys: String, CodingKey {
        case audience
    }

    private struct Audience: Decodable {
        let kind: String
        let key: String
        let name: String

        var mention: Mention? {
            switch kind {
            case "project": Mention(kind: .project, key: key, name: name, detail: key)
            case "dataset": Mention(kind: .dataset, key: key, name: name)
            default: nil
            }
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        created = try container.decode(Date.self, forKey: .created)
        updated = try container.decode(Date.self, forKey: .updated)
        pinned = try container.decode(Bool.self, forKey: .pinned)
        area = try container.decode(String.self, forKey: .area)
        if let mentions = try container.decodeIfPresent([Mention].self, forKey: .mentions) {
            self.mentions = mentions
        } else {
            let earlier = try decoder.container(keyedBy: EarlierKeys.self)
            mentions = (try earlier.decodeIfPresent(Audience.self, forKey: .audience)?.mention).map { [$0] } ?? []
        }
        messages = try container.decode([Message].self, forKey: .messages)
        steps = try container.decodeIfPresent([Step].self, forKey: .steps) ?? []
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
        ([title] + mentions.map(\.name) + messages.map(\.text)).joined(separator: " ").lowercased()
    }

    public var isEmpty: Bool { messages.isEmpty }
}
