import Foundation

public enum ProjectArrangement: String, CaseIterable, Sendable {
    case rows
    case tiles
    case board

    public var key: String { "projects.layout." + rawValue }
}

public struct PhaseChange: Sendable, Equatable {
    public let project: String
    public let before: String
    public let after: String
    public let at: Date
}
