import Core
import Foundation

public enum SetupFailure: Error, Equatable, Sendable {
    case cancelled
    case probeFailed(Hint)
    case duplicate
    case keychain(Int32)

    public var hint: Hint {
        switch self {
        case .cancelled: Hint(text: "hub.error.cancelled")
        case .probeFailed(let hint): hint
        case .duplicate: Hint(text: "hub.error.duplicate")
        case .keychain(let status): Hint(text: "hub.error.keychain", detail: String(status))
        }
    }
}
