import Foundation

public enum Cadence: Codable, Equatable, Sendable {
    case off
    case manual
    case every(Duration)
    case push
    case hook
}
