import Core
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
}

@MainActor
public final class AuditStore: AuditPort {
    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    public func append(_ entry: AuditEntry) throws {
        try database.write { db in
            try AuditRecord(entry).insert(db)
        }
    }
}
