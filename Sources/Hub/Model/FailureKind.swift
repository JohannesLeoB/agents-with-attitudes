import Core
import Foundation

public enum FailureKind: String, Codable, Equatable, Sendable {
    case transient
    case signIn
    case rejected
}
