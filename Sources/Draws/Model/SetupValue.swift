import Foundation

public enum SetupLevel: String, CaseIterable, Sendable {
    case standard = "default"
    case company
    case workshop
    case user
    case project

    public var key: String { "draws.level." + rawValue }

    var rank: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

public enum SetupStatus: String, Sendable {
    case decided
    case proposed
    case open

    public var key: String { "draws.status." + rawValue }
}

public struct SetupValue: Equatable, Sendable {
    public let path: String
    public let value: String
    public let level: SetupLevel
    public let status: SetupStatus
    public let evidence: String
    public let note: String
    public let layer: String

    public var decided: Bool { status == .decided }
}
