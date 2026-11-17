import Foundation

public enum MediaSidecarStatus: Equatable, Sendable {
    case loaded
    case cloud
    case unreadable
}

public struct MediaSidecar: Sendable, Equatable {
    public var fields: [String: MediaFields]
    public var status: MediaSidecarStatus

    public init(fields: [String: MediaFields] = [:], status: MediaSidecarStatus = .loaded) {
        self.fields = fields
        self.status = status
    }
}
