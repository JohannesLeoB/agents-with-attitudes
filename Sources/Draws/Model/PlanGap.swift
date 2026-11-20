import Foundation

public enum PlanGap: String, Sendable {
    case noSheet
    case noZone

    public var key: String { "draws.plan." + rawValue }
}
