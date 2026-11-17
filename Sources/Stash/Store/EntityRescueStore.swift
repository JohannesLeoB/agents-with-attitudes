import Foundation
import SQLite3
import SwiftData

public struct RescuedEntities {
    public struct BasketRow { let uid: UUID; let name: String; let created: Date }
    public struct BasketLineRow { let basketUID: UUID; let position: Int; let quantity: Int }
    public struct CheckoutRow {
        public let uid: UUID
        public let receiptNumber: Int
        public let date: Date
        public let recipient: String
        public let note: String
        public let basketName: String
        public let reverted: Bool
        public let revertedDate: Date?
    }
    public struct CheckoutLineRow { let checkoutUID: UUID; let position: Int; let quantity: Int; let name: String }

    public var baskets: [BasketRow] = []
    public var basketLines: [BasketLineRow] = []
    public var checkouts: [CheckoutRow] = []
    public var checkoutLines: [CheckoutLineRow] = []

    public var isEmpty: Bool { baskets.isEmpty && basketLines.isEmpty && checkouts.isEmpty && checkoutLines.isEmpty }
}

public enum EntityRescueStore {
    public static func read(storeURL: URL) -> RescuedEntities {
        var snapshot = RescuedEntities()
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return snapshot }
        var handle: OpaquePointer?
        guard sqlite3_open_v2(storeURL.path, &handle, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK, let db = handle else {
            sqlite3_close(handle)
            return snapshot
        }
        defer { sqlite3_close(db) }
        func rows(_ table: String, _ sql: String, _ read: (OpaquePointer) -> Void) {
            guard tableExists(db, table) else { return }
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
                sqlite3_finalize(statement)
                return
            }
            defer { sqlite3_finalize(statement) }
            while sqlite3_step(statement) == SQLITE_ROW { read(statement) }
        }
        rows("ZKORB", "SELECT ZUID, ZNAME, ZCREATED FROM ZKORB") { row in
            guard let uid = uuid(row, 0) else { return }
            snapshot.baskets.append(.init(uid: uid, name: text(row, 1), created: date(row, 2) ?? Date()))
        }
        rows("ZKORBZEILE", "SELECT ZKORBUID, ZPOS, ZQTY FROM ZKORBZEILE") { row in
            guard let uid = uuid(row, 0) else { return }
            snapshot.basketLines.append(.init(basketUID: uid, position: Int(sqlite3_column_int64(row, 1)), quantity: Int(sqlite3_column_int64(row, 2))))
        }
        rows("ZAUSGABE", "SELECT ZUID, ZBELEGNR, ZDATE, ZEMPFAENGER, ZNOTE, ZKORBNAME, ZREVERTED, ZREVERTEDDATE FROM ZAUSGABE") { row in
            guard let uid = uuid(row, 0) else { return }
            snapshot.checkouts.append(.init(uid: uid, receiptNumber: Int(sqlite3_column_int64(row, 1)), date: date(row, 2) ?? Date(),
                                            recipient: text(row, 3), note: text(row, 4), basketName: text(row, 5),
                                            reverted: sqlite3_column_int64(row, 6) != 0, revertedDate: date(row, 7)))
        }
        rows("ZAUSGABEZEILE", "SELECT ZAUSGABEUID, ZPOS, ZQTY, ZBEZEICHNUNG FROM ZAUSGABEZEILE") { row in
            guard let uid = uuid(row, 0) else { return }
            snapshot.checkoutLines.append(.init(checkoutUID: uid, position: Int(sqlite3_column_int64(row, 1)),
                                                quantity: Int(sqlite3_column_int64(row, 2)), name: text(row, 3)))
        }
        return snapshot
    }

    @MainActor
    public static func restore(_ snapshot: RescuedEntities, into context: ModelContext) {
        guard !snapshot.isEmpty else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Basket>())) ?? 0
        let existingCheckouts = (try? context.fetchCount(FetchDescriptor<Checkout>())) ?? 0
        guard existing == 0, existingCheckouts == 0 else { return }
        for row in snapshot.baskets {
            let basket = Basket(name: row.name)
            basket.uid = row.uid
            basket.created = row.created
            context.insert(basket)
        }
        for row in snapshot.basketLines {
            context.insert(BasketLine(basketUID: row.basketUID, position: row.position, qty: row.quantity))
        }
        for row in snapshot.checkouts {
            let checkout = Checkout(receiptNumber: row.receiptNumber, recipient: row.recipient, note: row.note, basketName: row.basketName)
            checkout.uid = row.uid
            checkout.date = row.date
            checkout.reverted = row.reverted
            checkout.revertedDate = row.revertedDate
            context.insert(checkout)
        }
        for row in snapshot.checkoutLines {
            context.insert(CheckoutLine(checkoutUID: row.checkoutUID, position: row.position, qty: row.quantity, name: row.name))
        }
        context.saveLogged()
    }

    private static func tableExists(_ db: OpaquePointer, _ name: String) -> Bool {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?", -1, &statement, nil) == SQLITE_OK,
              let statement else { return false }
        sqlite3_bind_text(statement, 1, name, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        return sqlite3_step(statement) == SQLITE_ROW
    }

    private static func text(_ row: OpaquePointer, _ column: Int32) -> String {
        guard let pointer = sqlite3_column_text(row, column) else { return "" }
        return String(cString: pointer)
    }

    private static func date(_ row: OpaquePointer, _ column: Int32) -> Date? {
        guard sqlite3_column_type(row, column) != SQLITE_NULL else { return nil }
        return Date(timeIntervalSinceReferenceDate: sqlite3_column_double(row, column))
    }

    private static func uuid(_ row: OpaquePointer, _ column: Int32) -> UUID? {
        guard sqlite3_column_bytes(row, column) == 16, let blob = sqlite3_column_blob(row, column) else { return nil }
        let bytes = blob.bindMemory(to: UInt8.self, capacity: 16)
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}
