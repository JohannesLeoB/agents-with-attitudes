import Foundation

public enum MediaFailure: String, Error, Equatable, Sendable {
    case unreachable, sidecarCloud, sidecarUnreadable, sidecarUnwritable

    public var key: String { "stash.media.failure." + rawValue }
}
