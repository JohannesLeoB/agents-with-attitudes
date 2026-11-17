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

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        lastPull = try values.decodeIfPresent(Date.self, forKey: .lastPull)
        cursor = try values.decodeIfPresent(Date.self, forKey: .cursor)
        rows = try values.decodeIfPresent(Int.self, forKey: .rows) ?? 0
    }
}
