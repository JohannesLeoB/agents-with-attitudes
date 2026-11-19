import Foundation

public struct TurnActivity: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case done
        case running
        case failed
    }

    public let label: String
    public let state: State
    public let seconds: Double?

    public var failed: Bool { state == .failed }

    public var name: String { ActivityEngine.split(label).name }

    public var detail: String? { ActivityEngine.split(label).detail }
}

public enum TurnPiece: Equatable, Sendable {
    case activities([TurnActivity])
    case block(TurnBlock)
}
