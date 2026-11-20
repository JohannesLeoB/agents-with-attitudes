import Core
import Foundation
import GRDB
import Storage

final class ConnectorStore: ConnectorPort {
    private let database: SQLiteStore

    init(database: SQLiteStore) {
        self.database = database
    }

    func load() throws -> [Connector] {
        try database.read { db in
            try Row.fetchAll(db, sql: "SELECT json FROM inlet ORDER BY rowid").compactMap { row in
                let data: Data = row["json"]
                do {
                    var connector = try JSONDecoder().decode(Connector.self, from: data)
                    connector.state = SettingEngine.durable(connector.state)
                    return connector
                } catch {
                    Log.failure("ConnectorUndecoded", detail: String(describing: error))
                    return Self.placeholder(data, error: error)
                }
            }
        }
    }

    private static func placeholder(_ data: Data, error: any Error) -> Connector? {
        guard let fields = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let id = fields["id"] as? String, let provider = fields["provider"] as? String else { return nil }
        return Connector(id: id, provider: provider, capabilities: [], owner: .company, title: fields["title"] as? String ?? provider,
                         account: fields["account"] as? String ?? "",
                         state: .failed(Hint(text: HintEngine.failedText, detail: String(describing: error), fixIn: .connector(id))))
    }

    func save(_ connector: Connector, slots: [String]? = nil) throws {
        try database.write { db in
            var row = connector
            if row.state != SettingEngine.durable(row.state) {
                let old = try Data.fetchOne(db, sql: "SELECT json FROM inlet WHERE id = ?", arguments: [connector.id])
                let stored = old.flatMap { try? JSONDecoder().decode(Connector.self, from: $0) }
                row.state = SettingEngine.durable(stored?.state ?? row.state)
            }
            let data = try JSONEncoder().encode(row)
            try db.execute(sql: "INSERT INTO inlet (id, json) VALUES (?, ?) ON CONFLICT(id) DO UPDATE SET json = excluded.json",
                           arguments: [connector.id, data])
            if let slots {
                let marks = slots.map { _ in "?" }.joined(separator: ", ")
                let keep = slots.isEmpty ? "" : " AND name NOT IN (\(marks))"
                try db.execute(sql: "DELETE FROM key_slot WHERE inlet = ?" + keep,
                               arguments: StatementArguments([connector.id] + slots))
                for name in slots {
                    try db.execute(sql: "INSERT OR REPLACE INTO key_slot (inlet, name) VALUES (?, ?)",
                                   arguments: [connector.id, name])
                }
            }
        }
    }

    func loadReports() throws -> [Connector.ID: [ReportEntry]] {
        try database.read { db in
            var result: [Connector.ID: [ReportEntry]] = [:]
            for row in try Row.fetchAll(db, sql: "SELECT json FROM inlet_report ORDER BY seq DESC") {
                let data: Data = row["json"]
                if let entry = try? JSONDecoder().decode(ReportEntry.self, from: data) {
                    result[entry.connector, default: []].append(entry)
                }
            }
            return result
        }
    }

    func append(_ entry: ReportEntry, limit: Int) throws {
        let data = try JSONEncoder().encode(entry)
        try database.write { db in
            try db.execute(sql: "INSERT INTO inlet_report (inlet, at, json) VALUES (?, ?, ?)",
                           arguments: [entry.connector, entry.at.timeIntervalSince1970, data])
            try db.execute(sql: """
                DELETE FROM inlet_report WHERE inlet = ? AND seq NOT IN
                (SELECT seq FROM inlet_report WHERE inlet = ? ORDER BY seq DESC LIMIT ?)
                """, arguments: [entry.connector, entry.connector, limit])
        }
    }

    func slots(of connector: Connector.ID) throws -> [String] {
        try database.read { db in
            try String.fetchAll(db, sql: "SELECT name FROM key_slot WHERE inlet = ? ORDER BY name", arguments: [connector])
        }
    }

    func delete(_ connector: Connector.ID) throws {
        try database.write { db in
            try db.execute(sql: "DELETE FROM inlet_report WHERE inlet = ?", arguments: [connector])
            try db.execute(sql: "DELETE FROM key_slot WHERE inlet = ?", arguments: [connector])
            try db.execute(sql: "DELETE FROM inlet WHERE id = ?", arguments: [connector])
        }
    }
}
