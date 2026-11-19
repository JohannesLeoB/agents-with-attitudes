import Estimate
import Foundation
import Hub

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

    var text: String {
        blocks.compactMap { if case .text(let value) = $0 { value } else { nil } }.joined(separator: "\n")
    }
}
