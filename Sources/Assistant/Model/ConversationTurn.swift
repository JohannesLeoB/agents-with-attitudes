import Foundation

public struct ConversationTurn: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case user
        case assistant
        case streaming
        case failed
    }

    public let id: UUID
    public let kind: Kind
    public let blocks: [TurnBlock]
    public var feedback: Feedback?

    public var text: String {
        blocks.compactMap { if case .text(let value) = $0 { value } else { nil } }.joined(separator: "\n\n")
    }
}

public enum TurnBlock: Equatable, Sendable {
    case activity(label: String, failed: Bool, seconds: Double?)
    case text(String)
    case draft(DraftSummary)
    case estimate(minNet: Double, maxNet: Double, midNet: Double, confidence: Double, evidenceCount: Int)
    case breakdown(lines: Int)
    case file(String)
    case stockChange(StockChange)
    case proposal(Proposal)
    case running(String)
    case handout(Handout)
    case unreadable
    case sources([WebSource])
    case answerFile(AnswerFile)

    var isFile: Bool {
        switch self {
        case .file: true
        case .answerFile(let file): !file.consulted
        default: false
        }
    }
}

public struct DraftSummary: Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case mail
        case contact
        case task
        case appointment
        case file
        case calendar
    }

    public let kind: Kind
    public let title: String
    public let line: String?
    public let link: URL?

    init(kind: Kind, title: String, line: String? = nil, link: URL? = nil) {
        self.kind = kind
        self.title = title
        self.line = line.flatMap { $0.isEmpty ? nil : $0 }
        self.link = link
    }
}
