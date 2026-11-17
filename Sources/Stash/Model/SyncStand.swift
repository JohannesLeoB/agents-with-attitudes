import Foundation

public struct SyncStand: Codable, Equatable, Sendable {
    public var lastPull: Date?
    public var cursor: Date?
    public var rows: Int

    public init(lastPull: Date? = nil, cursor: Date? = nil, rows: Int = 0) {
        self.lastPull = lastPull
        self.cursor = cursor
        self.rows = rows
    }
}
