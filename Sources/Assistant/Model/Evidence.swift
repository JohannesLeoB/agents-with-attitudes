import Foundation

public struct Evidence: Equatable, Sendable, Identifiable {
    public enum Kind: String, CaseIterable, Sendable {
        case sources
        case proposals
        case files
        case estimate
        case mail
        case plan
    }

    public let kind: Kind
    public var reads: [String] = []
    public var links: [WebSource] = []
    public var changes: [StockChange] = []
    public var proposals: [Proposal] = []
    public var drafts: [DraftSummary] = []
    public var files: [String] = []
    public var answers: [AnswerFile] = []
    public var handouts: [Handout] = []
    public var ranges: [EstimateRange] = []
    public var lines = 0
    public var steps: [PlanStep] = []

    public var id: String { kind.rawValue }

    public var count: Int {
        reads.count + links.count + changes.count + proposals.count + drafts.count + files.count + answers.count + handouts.count + ranges.count + steps.count
    }

    init(kind: Kind) {
        self.kind = kind
    }
}

public struct EstimateRange: Equatable, Sendable {
    public let low: Double
    public let high: Double
}
