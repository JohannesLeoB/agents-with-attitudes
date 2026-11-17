import Foundation

public enum MediaSort: String, CaseIterable, Identifiable, Sendable {
    case name, modified, created, captured, size

    public var id: String { rawValue }

    public var key: String { "stash.media.sort." + rawValue }
}
