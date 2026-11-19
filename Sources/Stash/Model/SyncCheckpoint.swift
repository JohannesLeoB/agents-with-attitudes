import Foundation

public struct SyncCheckpoint: Codable, Equatable, Sendable {
    public var lastPull: Date?
    public var cursor: Date?
    public var rows: Int
    public var fingerprint: String?

    public init(lastPull: Date? = nil, cursor: Date? = nil, rows: Int = 0, fingerprint: String? = nil) {
        self.lastPull = lastPull
        self.cursor = cursor
        self.rows = rows
        self.fingerprint = fingerprint
    }
}
