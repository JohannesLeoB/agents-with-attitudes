import Core
import Design
import Foundation
import GRDB
import LocalAuthentication
import Security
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
                guard var connector = try? JSONDecoder().decode(Connector.self, from: data) else { return nil }
                connector.state = SettingEngine.durable(connector.state)
                return connector
            }
        }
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

public struct ConnectorCatalogStore: ConnectorCatalogPort {
    public let entries: [ConnectorInfo]

    init(entries: [ConnectorInfo]) {
        self.entries = entries
    }

    public func info(_ id: String) -> ConnectorInfo? { entries.first { $0.id == id } }

    public func info(forProvider provider: String) -> ConnectorInfo? {
        entries.first { $0.providers.contains(provider) }
    }

    public static let standard = ConnectorCatalogStore(entries: [
        ConnectorInfo(
            id: "google", access: .browser, companyOwned: false, fields: [],
            areas: [ConnectorArea(id: "mail", capability: .mail), ConnectorArea(id: "contacts", capability: .contacts),
                    ConnectorArea(id: "files", capability: .files)],
            extras: [], listsAccounts: false, providers: ["google"], logo: ConnectorLogo(resource: "google", kind: .mark),
            hosts: ["accounts.google.com", "oauth2.googleapis.com", "gmail.googleapis.com", "people.googleapis.com", "www.googleapis.com"]),
        ConnectorInfo(
            id: "mailaccounts", access: .password, companyOwned: false, fields: [],
            areas: [ConnectorArea(id: "mail", capability: .mail)], extras: [],
            listsAccounts: true, providers: ["imap", "microsoft"], logo: ConnectorLogo(resource: "mailaccounts", kind: .mark)),
        ConnectorInfo(
            id: "clickup", access: .key, companyOwned: false, fields: [ConnectorField(id: "token", secret: true)],
            areas: [ConnectorArea(id: "phases", capability: .tasks), ConnectorArea(id: "taskFields", capability: .tasks)],
            extras: [], listsAccounts: false, providers: ["clickup"], logo: ConnectorLogo(resource: "clickup", kind: .mark),
            hosts: ["api.clickup.com"]),
        ConnectorInfo(
            id: "clockodo", access: .emailKey, companyOwned: false,
            fields: [ConnectorField(id: "email", secret: false), ConnectorField(id: "key", secret: true),
                     ConnectorField(id: "user", secret: false, optional: true)],
            areas: [], extras: [], listsAccounts: false, providers: ["clockodo"],
            logo: ConnectorLogo(resource: "clockodo", kind: .full, ground: \.clockodoBlue), hosts: ["my.clockodo.com"]),
        ConnectorInfo(
            id: "claude", access: .key, companyOwned: false,
            fields: [ConnectorField(id: "key", secret: true),
                     ConnectorField(id: "model", secret: false, optional: true, fallbackKey: "settings.value.default", picked: true)],
            areas: [], extras: [], listsAccounts: false, providers: ["claude"],
            logo: ConnectorLogo(resource: "claude", kind: .full, ground: \.claudeClay), hosts: ["api.anthropic.com"]),
        ConnectorInfo(
            id: "airtable", access: .key, companyOwned: true,
            fields: [ConnectorField(id: "base", secret: false), ConnectorField(id: "token", secret: true)],
            areas: [ConnectorArea(id: "projects", capability: nil)],
            extras: [ConnectorExtra(id: "cache", capability: nil, kind: .clear, actionKey: "settings.action.clear")],
            listsAccounts: false,
            providers: ["airtable"], logo: ConnectorLogo(resource: "airtable", kind: .mark), hosts: ["api.airtable.com"]),
        ConnectorInfo(
            id: "sevdesk", access: .key, companyOwned: true, fields: [ConnectorField(id: "token", secret: true)],
            areas: [], extras: [], listsAccounts: false, providers: ["sevdesk"],
            logo: ConnectorLogo(resource: "sevdesk", kind: .full, ground: \.sevdeskRed), hosts: ["my.sevdesk.de"]),
        ConnectorInfo(
            id: "dhl", access: .key, companyOwned: true,
            fields: [ConnectorField(id: "key", secret: true), ConnectorField(id: "shipKey", secret: true, optional: true),
                     ConnectorField(id: "secret", secret: true, optional: true), ConnectorField(id: "user", secret: false, optional: true),
                     ConnectorField(id: "password", secret: true, optional: true),
                     ConnectorField(id: "billing", secret: false, optional: true)],
            areas: [], extras: [], listsAccounts: false, providers: ["dhl"],
            logo: ConnectorLogo(resource: "dhl", kind: .wide, ground: \.dhlYellow), hosts: ["api-eu.dhl.com"]),
    ])
}

public final class CostStore: CostPort {
    private let database: SQLiteStore

    public init(database: SQLiteStore) {
        self.database = database
    }

    static func day(of date: Date) -> Int {
        Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    public func book(_ item: CostItem) {
        let day = Self.day(of: item.at)
        do {
            try database.write { db in
                try db.execute(sql: """
                    INSERT INTO cost_day (inlet, capability, day, calls, bytes, tokens) VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(inlet, capability, day) DO UPDATE SET
                        calls = calls + excluded.calls, bytes = bytes + excluded.bytes, tokens = tokens + excluded.tokens
                    """, arguments: [item.connector, item.capability.rawValue, day, item.cost.calls, item.cost.bytes, item.cost.tokens])
            }
        } catch {
            Log.failure("CostNotBooked", detail: String(describing: error))
        }
    }
}

public struct KeychainStore: KeychainPort {
    static let encodingStatus: Int32 = -1
    static let missingOwnerStatus: OSStatus = -67068

    private let prefix: String

    public init(prefix: String = AppIdentity.keychainPrefix) {
        self.prefix = prefix
    }

    static func keychainService(for slot: KeySlot, prefix: String = AppIdentity.keychainPrefix) -> String {
        prefix + "hub." + slot.connector
    }

    static func account(for slot: KeySlot) -> String {
        slot.name
    }

    private func identity(_ slot: KeySlot) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: Self.keychainService(for: slot, prefix: prefix),
            kSecAttrAccount: Self.account(for: slot),
        ]
    }

    public func put(_ value: String, at slot: KeySlot) throws {
        guard let data = value.data(using: .utf8) else { throw KeychainFailure.status(Self.encodingStatus) }
        let query = identity(slot)
        let added = SecItemAdd(query.merging([kSecValueData: data]) { _, new in new } as CFDictionary, nil)
        if added == errSecSuccess { return }
        guard added == errSecDuplicateItem else { throw KeychainFailure.status(added) }
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        if updated == errSecSuccess { return }
        let removed = SecItemDelete(query as CFDictionary)
        guard removed == errSecSuccess || removed == errSecItemNotFound else { throw KeychainFailure.status(removed) }
        let readded = SecItemAdd(query.merging([kSecValueData: data]) { _, new in new } as CFDictionary, nil)
        guard readded == errSecSuccess else { throw KeychainFailure.status(readded) }
    }

    public func get(_ slot: KeySlot) throws -> String? {
        let context = LAContext()
        context.interactionNotAllowed = true
        let query = identity(slot).merging([
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne,
            kSecUseAuthenticationContext: context,
        ]) { _, new in new }
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound || status == Self.missingOwnerStatus { return nil }
        guard status == errSecSuccess else { throw KeychainFailure.status(status) }
        guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
            throw KeychainFailure.status(Self.encodingStatus)
        }
        return value
    }

    public func delete(_ slot: KeySlot) throws {
        let status = SecItemDelete(identity(slot) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound || status == Self.missingOwnerStatus else {
            throw KeychainFailure.status(status)
        }
    }
}
