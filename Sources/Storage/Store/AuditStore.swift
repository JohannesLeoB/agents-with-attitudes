import Foundation
import GRDB

private struct AuditRecord: Codable, FetchableRecord, PersistableRecord {
    static var databaseTableName: String { "auditEntries" }

    var id: String
    var timestamp: Double
    var actorUserID: String
    var projectID: String
    var action: String
    var summary: String

    init(_ entry: AuditEntry) {
        id = entry.id.uuidString
        timestamp = entry.timestamp.timeIntervalSince1970
        actorUserID = entry.actorUserID
        projectID = entry.projectID
        action = entry.action.rawValue
        summary = entry.summary
    }

    var entry: AuditEntry? {
        guard let id = UUID(uuidString: id), let action = AuditAction(rawValue: action) else { return nil }
        return AuditEntry(id: id, timestamp: Date(timeIntervalSince1970: timestamp), actorUserID: actorUserID,
                          projectID: projectID, action: action, summary: summary)
    }
}

@MainActor
public final class AuditStore: AuditPort {
    public private(set) var entries: [AuditEntry] = []

    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    public func load() throws {
        let records = try database.read { db in
            try AuditRecord.order(Column("timestamp").desc).fetchAll(db)
        }
        entries = records.compactMap(\.entry)
    }

    public func append(_ entry: AuditEntry) throws {
        try database.write { db in
            try AuditRecord(entry).insert(db)
        }
        entries.insert(entry, at: 0)
    }
}

private struct ConnectorLogRecord: Codable, FetchableRecord, PersistableRecord {
    static var databaseTableName: String { "integrationLog" }

    var id = UUID().uuidString
    var timestamp = Date().timeIntervalSince1970
    var connectorID: String
    var actorUserID: String
    var action: String
    var errorMessage: String?
    var summary: String

    enum CodingKeys: String, CodingKey {
        case id, timestamp, actorUserID, action, errorMessage, summary
        case connectorID = "integrationID"
    }

    init(_ entry: ConnectorLogEntry) {
        connectorID = entry.connectorID
        actorUserID = entry.actorUserID
        action = entry.action.rawValue
        errorMessage = entry.errorMessage
        summary = entry.summary
    }
}

private let connectorLogLimit = 500

@MainActor
public final class ConnectorLogStore {
    public private(set) var entries: [ConnectorLogEntry] = []
    public private(set) var writeFailed = false

    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    public func log(connectorID: String, actorUserID: String, action: ConnectorLogAction, errorMessage: String? = nil, summary: String) {
        let entry = ConnectorLogEntry(connectorID: connectorID, actorUserID: actorUserID, action: action,
                                     errorMessage: errorMessage, summary: summary)
        do {
            try database.write { db in
                try ConnectorLogRecord(entry).insert(db)
            }
            writeFailed = false
        } catch {
            writeFailed = true
        }
        entries.insert(entry, at: 0)
        if entries.count > connectorLogLimit { entries.removeLast(entries.count - connectorLogLimit) }
    }
}
