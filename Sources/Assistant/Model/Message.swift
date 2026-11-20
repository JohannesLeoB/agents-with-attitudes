import Foundation

public enum MessageRole: String, Codable, Sendable, Equatable {
    case user
    case assistant
}

public enum TurnStatus: Codable, Sendable, Equatable {
    case complete
    case streaming
    case failed(String)
}

public enum Feedback: String, Codable, Sendable, CaseIterable {
    case helpful
    case tooLong = "too_long"
    case inaccurate
    case wrongFile = "wrong_file"

    public static let reasons: [Feedback] = [.tooLong, .inaccurate, .wrongFile]
}

public struct Message: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    var role: MessageRole
    var blocks: [ContentBlock]
    public var status: TurnStatus
    var createdAt: Date
    var feedback: Feedback?

    private enum CodingKeys: String, CodingKey {
        case id, role, blocks, status, createdAt, feedback
    }

    init(id: UUID = UUID(), role: MessageRole, blocks: [ContentBlock], status: TurnStatus = .complete,
                createdAt: Date = Date()) {
        self.id = id
        self.role = role
        self.blocks = blocks
        self.status = status
        self.createdAt = createdAt
    }

    static func text(_ text: String, role: MessageRole, status: TurnStatus = .complete) -> Message {
        Message(role: role, blocks: [.text(text)], status: status)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        role = try container.decode(MessageRole.self, forKey: .role)
        blocks = try container.decode([Readable].self, forKey: .blocks).map(\.block)
        status = try container.decode(TurnStatus.self, forKey: .status)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        feedback = try container.decodeIfPresent(Feedback.self, forKey: .feedback)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(role, forKey: .role)
        try container.encode(blocks.map(Writable.init), forKey: .blocks)
        try container.encode(status, forKey: .status)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(feedback, forKey: .feedback)
    }

    private struct Readable: Decodable {
        let block: ContentBlock

        init(from decoder: any Decoder) throws {
            if let block = try? ContentBlock(from: decoder) {
                self.block = block
            } else {
                block = .unreadable((try? JSONEncoder().encode(JSONValue(from: decoder))) ?? Data())
            }
        }
    }

    private struct Writable: Encodable {
        let block: ContentBlock

        func encode(to encoder: any Encoder) throws {
            if case .unreadable(let raw) = block, let value = try? JSONDecoder().decode(JSONValue.self, from: raw) {
                try value.encode(to: encoder)
            } else {
                try block.encode(to: encoder)
            }
        }
    }

    var text: String {
        blocks.compactMap { if case .text(let value) = $0 { value } else { nil } }.joined(separator: "\n")
    }
}
