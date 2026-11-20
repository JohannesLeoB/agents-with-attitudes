import Assistant
import Core
import Foundation
import GRDB
import Hub
import Storage

public struct ReceiptStore: ReceiptPort {
    static let legacyKey = "sevdesk.receipts"

    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    public func receipts() async -> [ReceiptEntry] {
        all().map {
            ReceiptEntry(
                kind: $0.kind, number: $0.number, projectNumber: $0.projectNumber,
                customerName: $0.customerName, createdAt: $0.createdAt)
        }
    }

    public func all() -> [Receipt] {
        let rows: [Data]
        do {
            rows = try database.read { db in
                try Data.fetchAll(db, sql: "SELECT json FROM sevdeskReceipts ORDER BY seq")
            }
        } catch {
            Log.failure("ReceiptsUnreadable", detail: String(describing: error))
            rows = []
        }
        return rows.compactMap { try? JSONDecoder().decode(Receipt.self, from: $0) }
    }

    public func register(_ receipt: Receipt) throws {
        let data = try JSONEncoder().encode(receipt)
        try database.write { db in
            try db.execute(sql: "INSERT OR IGNORE INTO sevdeskReceipts (orderID, json) VALUES (?, ?)", arguments: [receipt.orderID, data])
        }
    }

    public func adopt(legacy defaults: UserDefaults) throws {
        guard let data = defaults.data(forKey: Self.legacyKey) else { return }
        let legacy: [Receipt]
        do {
            legacy = try JSONDecoder().decode([Receipt].self, from: data)
        } catch {
            Log.failure("LegacyReceiptsUnreadable", detail: String(describing: error))
            return
        }
        for receipt in legacy { try register(receipt) }
        defaults.removeObject(forKey: Self.legacyKey)
    }
}
