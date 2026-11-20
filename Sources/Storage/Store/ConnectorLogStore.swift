import Core
import Foundation
import GRDB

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

@MainActor
public final class ConnectorLogStore {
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
        } catch {
            Log.failure("ConnectorLogUnwritten", detail: String(describing: error))
        }
    }
}
