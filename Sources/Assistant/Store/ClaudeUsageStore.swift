import Core
import Foundation
import GRDB
import Hub
import Storage

public final class ClaudeUsageStore: UsagePort {
    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    static func day(of date: Date, in zone: TimeZone = .current) -> Int {
        let local = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))
        return Int((local / UsageEngine.secondsPerDay).rounded(.down))
    }

    public func book(_ usage: TokenUsage, model: String, at date: Date) {
        let day = Self.day(of: date)
        do {
            try database.write { db in
                try db.execute(sql: """
                INSERT INTO claude_usage (day, model, calls, input, output, cacheRead, cacheWrite) VALUES (?, ?, 1, ?, ?, ?, ?)
                ON CONFLICT(day, model) DO UPDATE SET
                    calls = calls + 1, input = input + excluded.input, output = output + excluded.output,
                    cacheRead = cacheRead + excluded.cacheRead, cacheWrite = cacheWrite + excluded.cacheWrite
                """, arguments: [day, model, usage.input, usage.output, usage.cacheRead, usage.cacheWrite])
            }
        } catch {
            Log.failure("UsageUnsaved", detail: String(describing: error))
        }
    }

    public func totals(from start: Date) -> UsageTotals {
        let first = Self.day(of: start)
        do {
            return try database.read { db -> UsageTotals in
                guard let row = try Row.fetchOne(db, sql: """
                    SELECT COALESCE(SUM(input + cacheRead + cacheWrite), 0) AS input, COALESCE(SUM(output), 0) AS output,
                           COALESCE(SUM(calls), 0) AS calls, MIN(day) AS since,
                           COALESCE(SUM(cacheRead), 0) AS cacheRead, COALESCE(SUM(cacheWrite), 0) AS cacheWrite
                    FROM claude_usage WHERE day >= ?
                    """, arguments: [first]), (row["calls"] as Int? ?? 0) > 0 else { return UsageTotals() }
                let since = (row["since"] as Int?).map { Date(timeIntervalSince1970: Double($0) * UsageEngine.secondsPerDay) }
                return UsageTotals(input: row["input"], output: row["output"], calls: row["calls"], since: since,
                                   cacheRead: row["cacheRead"], cacheWrite: row["cacheWrite"])
            }
        } catch {
            Log.failure("UsageUnread", detail: String(describing: error))
            return UsageTotals()
        }
    }

    public func reset() {
        do {
            try database.write { db in try db.execute(sql: "DELETE FROM claude_usage") }
        } catch {
            Log.failure("UsageUnsaved", detail: String(describing: error))
        }
    }

    public func price(_ kind: UsagePrice) -> String {
        do {
            let raw = try database.read { db in
                try String.fetchOne(db, sql: "SELECT price FROM claude_price WHERE kind = ?", arguments: [kind.rawValue])
            }
            return raw ?? ""
        } catch {
            Log.failure("PriceUnread", detail: String(describing: error))
            return ""
        }
    }

    public func setPrice(_ text: String, for kind: UsagePrice) throws {
        try database.write { db in
            try db.execute(sql: "INSERT INTO claude_price (kind, price) VALUES (?, ?) ON CONFLICT(kind) DO UPDATE SET price = excluded.price",
                           arguments: [kind.rawValue, text])
        }
    }
}
