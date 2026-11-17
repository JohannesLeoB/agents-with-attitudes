import Foundation

public enum Stage: String, Codable, CaseIterable, Sendable, Identifiable {
    case planning
    case proof
    case final

    public var id: String { rawValue }

    public var key: String { "draws.stage." + rawValue }
}

public struct Edition: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var letter: String
    public var stage: Stage
    public var segments: String
    public var variant: String

    public init(id: String = UUID().uuidString, letter: String, stage: Stage = .planning, segments: String = "", variant: String = "A") {
        self.id = id
        self.letter = letter
        self.stage = stage
        self.segments = segments
        self.variant = variant
    }
}
