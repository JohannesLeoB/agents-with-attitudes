import Core
import Foundation
import GRDB
import Hub
import Storage

@MainActor
public final class MailboxStore: MailboxPort {
    let access: any AccessPort
    let database: SQLiteStore
    let outboxStore: OutboxStore
    let eventBus: Broadcast<MailboxEvent>
    let now: @Sendable () -> Date
    let range: @MainActor (Connector.ID) -> MailboxRange
    let names: @MainActor (Connector.ID) -> SenderNames
    let serverCopy: @MainActor (Connector.ID) -> ServerCopy
    let attachments: AttachmentFileStore
    var watcher: Task<Void, Never>?
    var expunging: [Connector.ID: Bool] = [:]
    var passes: [String: Task<Result<Void, HubFailure>, Never>] = [:]
    var followUps: [String: Task<Result<Void, HubFailure>, Never>] = [:]
    var syncLoops: [Connector.ID: Task<Void, Never>] = [:]
    var olderOffered: [String: Bool] = [:]
    var dirty: [Connector.ID: Set<String>] = [:]
    var running: [Connector.ID: Int] = [:]
    var syncing: Set<Connector.ID> = []
    var storing: Set<Connector.ID> = []
    var resync: Set<Connector.ID> = []
    var offerings: [Connector.ID: MailOffering] = [:]
    var sendLimits: [Connector.ID: Int] = [:]
    var progresses: [String: SyncProgress] = [:]
    var fetched: [Connector.ID: SyncProgress] = [:]

    public init(access: any AccessPort, database: SQLiteStore, outbox: OutboxStore, events: Broadcast<MailboxEvent>,
                now: @escaping @Sendable () -> Date = { Date() },
                range: @escaping @MainActor (Connector.ID) -> MailboxRange = { _ in .standard },
                names: @escaping @MainActor (Connector.ID) -> SenderNames = { _ in SenderNames() },
                serverCopy: @escaping @MainActor (Connector.ID) -> ServerCopy = { _ in .standard },
                attachmentDirectory: URL = FileManager.default.temporaryDirectory,
                attachmentSettings: @escaping @MainActor () -> MailStoreSettings = { MailStoreSettings() },
                attachmentRenew: @escaping @MainActor (Data) -> Void = { _ in }) {
        self.access = access
        self.database = database
        self.outboxStore = outbox
        self.eventBus = events
        self.now = now
        self.range = range
        self.names = names
        self.serverCopy = serverCopy
        self.attachments = AttachmentFileStore(database: database, directory: attachmentDirectory, now: now, settings: attachmentSettings,
                                               renew: attachmentRenew)
        outbox.mirror = self
        let stream = access.events
        watcher = Task { [weak self] in
            for await event in stream {
                guard let self else { return }
                await self.handle(event)
            }
        }
    }

    deinit {
        watcher?.cancel()
    }

    public var accounts: [Connector] {
        access.configured(for: .mail).map { connector in
            let chosen = names(connector.id).chosen.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !chosen.isEmpty else { return connector }
            var shown = connector
            shown.title = chosen
            return shown
        }
    }

    public var events: AsyncStream<MailboxEvent> { eventBus.stream }

    public var hasFiles: Bool { !access.connectors(for: .files).isEmpty }

    public func folders(_ connector: Connector.ID) -> [Folder] {
        Self.folders(database, connector)
    }

    nonisolated static func folders(_ database: SQLiteStore, _ connector: Connector.ID) -> [Folder] {
        MirrorEngine.withStarred((try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT id, name, role FROM mail_folder WHERE inlet = ? ORDER BY position", arguments: [connector])
                .map { Folder(id: $0["id"], name: $0["name"], role: FolderRole(rawValue: $0["role"]) ?? .other) }
        }) ?? [])
    }

    nonisolated static func folderID(_ database: SQLiteStore, _ connector: Connector.ID, role: FolderRole) -> String? {
        folders(database, connector).first { $0.role == role }?.id
    }

    func messages(_ connector: Connector.ID, folder: String) -> [MessageSummary] {
        Self.queryMessages(database, connector: connector, folder: folder)
    }

    public func cached(_ connector: Connector.ID, folder: String) async -> [MessageSummary] {
        let database = database
        return await Task.detached { Self.queryMessages(database, connector: connector, folder: folder) }.value
    }

    nonisolated private static func queryMessages(_ database: SQLiteStore, connector: Connector.ID, folder: String) -> [MessageSummary] {
        if folder == Folder.starredID { return starredMessages(database, connector: connector) }
        return (try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM mail_message WHERE inlet = ? AND folder = ? ORDER BY receivedAt DESC, id DESC",
                             arguments: [connector, folder]).map(summary)
        }) ?? []
    }

    public func lastSync(_ connector: Connector.ID, folder: String) -> Date? {
        let value = try? database.read { db in
            try Double.fetchOne(db, sql: "SELECT at FROM mail_sync WHERE inlet = ? AND folder = ?", arguments: [connector, folder])
        }
        return value.flatMap { $0 }.map { Date(timeIntervalSince1970: $0) }
    }

    public func unreadCount(_ connector: Connector.ID) -> Int {
        guard let inbox = inboxID(connector) else { return 0 }
        return unseenCount(connector, folder: inbox) ?? localUnseen(connector, inbox)
    }

    func localUnseen(_ connector: Connector.ID, _ folder: String) -> Int {
        let count = try? database.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM mail_message WHERE inlet = ? AND folder = ? AND seen = 0",
                             arguments: [connector, folder])
        }
        return count.flatMap { $0 } ?? 0
    }

    public func draftIDs(_ connector: Connector.ID) -> Set<String> {
        guard let drafts = folderID(connector, role: .drafts) else { return [] }
        let ids = try? database.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM mail_message WHERE inlet = ? AND folder = ?", arguments: [connector, drafts])
        }
        return Set(ids ?? [])
    }

    public func inboxOnly(_ connector: Connector.ID) -> Bool {
        if let port = (try? transport(connector)) as? any InboxOnlyPort { return port.inboxOnly }
        return (try? database.read { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM mail_pop WHERE inlet = ?)", arguments: [connector])
        }) ?? false
    }

    public func sendLimit(_ connector: Connector.ID) async -> Int? {
        if let known = sendLimits[connector] { return known }
        guard let port = (try? transport(connector)) as? any SendLimitPort, let limit = try? await port.sendLimit() else { return nil }
        sendLimits[connector] = limit
        return limit
    }

    public func usesLabels(_ connector: Connector.ID) -> Bool {
        ((try? transport(connector)) as? any LabelPort)?.usesLabels ?? false
    }

    public func refreshFolders(_ connector: Connector.ID) async throws(HubFailure) {
        let transport = try transport(connector)
        do {
            let folders = try await transport.listFolders()
            try replaceFolders(connector, folders)
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
        eventBus.emit(.foldersChanged(connector))
    }

    func list(_ transport: any MailTransportPort, connector: Connector.ID, folder: String, query: String?, pageToken: String?,
              size: Int) async throws(HubFailure) -> MessagePage {
        try await remote(connector) {
            try await transport.listMessages(folderID: folder, query: query, pageToken: pageToken, maxResults: size)
        }
    }

    func remote<T>(_ connector: Connector.ID, _ work: () async throws -> T) async throws(HubFailure) -> T {
        do {
            return try await work()
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
    }

    func write(_ connector: Connector.ID, _ work: () throws -> Void) throws(HubFailure) {
        do {
            try work()
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
    }

    public func body(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> MessageBody {
        if let kept = keptBody(connector, messageID: messageID) { return kept }
        let transport = try transport(connector)
        do {
            let fetched = try await transport.fetchBody(messageID: messageID)
            keepBody(connector, messageID: messageID, fetched)
            return fetched
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
    }

    public func setFlags(_ connector: Connector.ID, messageID: String, add: Set<Flag>, remove: Set<Flag>) async throws(HubFailure) {
        let transport = try transport(connector)
        do {
            try await transport.setFlags(messageID: messageID, add: add, remove: remove)
            try apply(connector, messageID: messageID, add: add, remove: remove)
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
        announceChange(connector, inboxID(connector) ?? "")
    }

    @discardableResult
    public func archive(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String? {
        let inbox = inboxID(connector)
        let header = header(connector, messageID: messageID)
        let target = folderID(connector, role: .archive)
        let (touched, landed) = try await perform(connector) { transport in
            try await transport.archive(messageID: messageID, folderID: target)
            let touched = try self.remove(connector, messageID: messageID, folder: inbox ?? "")
            return (touched, await Self.landed(transport, messageID, header: header, folder: target))
        }
        announce(connector, touched)
        return landed
    }

    @discardableResult
    public func move(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String? {
        try await transfer(connector, messageID: messageID, toFolder: toFolder, untrash: false)
    }

    @discardableResult
    public func untrash(_ connector: Connector.ID, messageID: String, toFolder: String) async throws(HubFailure) -> String? {
        try await transfer(connector, messageID: messageID, toFolder: toFolder, untrash: true)
    }

    private func transfer(_ connector: Connector.ID, messageID: String, toFolder: String, untrash: Bool) async throws(HubFailure) -> String? {
        let header = header(connector, messageID: messageID)
        let (touched, landed) = try await perform(connector) { transport in
            if untrash, let restoring = transport as? any UntrashPort { try await restoring.untrash(messageID: messageID) }
            try await transport.move(messageID: messageID, toFolderID: toFolder)
            let touched = try self.remove(connector, messageID: messageID, folder: nil)
            return (touched, await Self.landed(transport, messageID, header: header, folder: toFolder))
        }
        announce(connector, touched)
        return landed
    }

    @discardableResult
    public func trash(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> String? {
        let header = header(connector, messageID: messageID)
        let target = folderID(connector, role: .trash)
        let (touched, landed) = try await perform(connector) { transport in
            try await transport.trash(messageID: messageID, folderID: target)
            let touched = try self.remove(connector, messageID: messageID, folder: nil)
            return (touched, await Self.landed(transport, messageID, header: header, folder: target))
        }
        announce(connector, touched)
        return landed
    }

    private static func landed(_ transport: any MailTransportPort, _ messageID: String, header: String, folder: String?) async
        -> String? {
        guard messageID.contains(":") else { return messageID }
        guard let folder, !header.isEmpty,
              let page = try? await transport.listMessages(folderID: folder, query: nil, pageToken: nil, maxResults: MirrorEngine.landedSize) else {
            return nil
        }
        return page.messages.first { $0.messageIDHeader == header }?.id
    }

    public func offersSource(_ connector: Connector.ID) -> Bool {
        ((try? transport(connector)) as? any SourcePort)?.offersSource ?? false
    }

    public func source(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> Data {
        try await perform(connector) { transport in
            guard let source = transport as? any SourcePort else { throw MailFailure.unsupportedCapability("source") }
            return try await source.fetchSource(messageID: messageID)
        }
    }

    public func canPurge(_ connector: Connector.ID) -> Bool {
        expunging[connector] ?? false
    }

    public func checkPurge(_ connector: Connector.ID) async {
        guard expunging[connector] == nil, isConnected(connector), let purging = (try? transport(connector)) as? any PurgePort,
              let found = try? await purging.supportsPurge() else { return }
        expunging[connector] = found
    }

    private func isConnected(_ connector: Connector.ID) -> Bool {
        accounts.first { $0.id == connector }?.state.isConnected ?? false
    }

    public func purge(_ connector: Connector.ID, messageID: String) async throws(HubFailure) {
        guard canPurge(connector) else { throw HubFailure.capabilityMissing(connector, .mail) }
        let touched = try await perform(connector) { transport in
            guard let purging = transport as? any PurgePort else { throw MailFailure.unsupportedCapability("purge") }
            try await purging.purge(messageID: messageID)
            return try self.remove(connector, messageID: messageID, folder: nil)
        }
        announce(connector, touched)
    }

    @discardableResult
    public func markSpam(_ connector: Connector.ID, messageID: String, locates: Bool) async throws(HubFailure) -> String? {
        let header = header(connector, messageID: messageID)
        let target = folderID(connector, role: .spam)
        let (touched, landed) = try await perform(connector) { transport in
            try await transport.markSpam(messageID: messageID, folderID: target)
            let touched = try self.remove(connector, messageID: messageID, folder: nil)
            var landed: String?
            if locates { landed = await Self.landed(transport, messageID, header: header, folder: target) }
            return (touched, landed)
        }
        announce(connector, touched)
        return landed
    }

    public func attachment(_ connector: Connector.ID, messageID: String, attachmentID: String) async throws(HubFailure) -> Data {
        if let kept = await attachments.data(connector, message: messageID, attachment: attachmentID) { return kept }
        let data = try await perform(connector) { try await $0.fetchAttachment(messageID: messageID, attachmentID: attachmentID) }
        await keepAttachment(connector, messageID: messageID, attachmentID: attachmentID, data)
        return data
    }

    public func thread(_ connector: Connector.ID, messageID: String, threadID: String) async throws(HubFailure) -> [MessageSummary] {
        try await perform(connector) { try await $0.fetchThread(messageID: messageID, threadID: threadID) }
    }

    private func perform<T>(_ connector: Connector.ID, _ work: (any MailTransportPort) async throws -> T) async throws(HubFailure) -> T {
        let transport = try transport(connector)
        do {
            return try await work(transport)
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
    }

    func transport(_ connector: Connector.ID) throws(HubFailure) -> any MailTransportPort {
        try access.port((any MailTransportPort).self, for: connector)
    }

    private func announce(_ connector: Connector.ID, _ folders: [String]) {
        for folder in folders { announceChange(connector, folder) }
    }

    private func handle(_ event: ConnectorEvent) async {
        switch event {
        case .connectorChanged(let connector):
            expunging[connector] = nil
            offerings[connector] = nil
            eventBus.emit(.accountsChanged)
        case .connectorRemoved(let connector):
            expunging[connector] = nil
            offerings[connector] = nil
            await purgeConnector(connector)
        case .syncFinished(.mail, let connector):
            startSync(connector)
        case .syncFailed(.mail, let connector, let hint):
            eventBus.emit(.syncFailed(connector, hint))
        default:
            break
        }
    }

    private func purgeConnector(_ connector: Connector.ID) async {
        let prefix = connector + "\n"
        let running = passes.filter { $0.key.hasPrefix(prefix) }.map(\.value) + followUps.filter { $0.key.hasPrefix(prefix) }.map(\.value)
        running.forEach { $0.cancel() }
        let loop = syncLoops.removeValue(forKey: connector)
        loop?.cancel()
        for task in running { _ = await task.value }
        await loop?.value
        attachments.removeConnector(connector)
        let purge = { [database] in
            try database.write { db in
                for table in ["mail_message", "mail_folder", "mail_sync", "mail_cursor", "mail_outbox", "mail_draft", "mail_body", "mail_pop"] {
                    try db.execute(sql: "DELETE FROM \(table) WHERE inlet = ?", arguments: [connector])
                }
            }
        }
        do {
            try purge()
        } catch {
            do {
                try purge()
            } catch {
                Log.failure("MailPurgeFailed", detail: String(describing: error))
                return
            }
        }
        olderOffered = olderOffered.filter { !$0.key.hasPrefix(prefix) }
        progresses = progresses.filter { !$0.key.hasPrefix(prefix) }
        syncing.remove(connector)
        storing.remove(connector)
        resync.remove(connector)
        dirty[connector] = nil
        sendLimits[connector] = nil
        fetched[connector] = nil
        let changed = outboxStore.forget(connector)
        eventBus.emit(.foldersChanged(connector))
        if changed { eventBus.emit(.outboxChanged) }
        eventBus.emit(.accountsChanged)
    }

    private func startSync(_ connector: Connector.ID) {
        guard !syncing.contains(connector) else {
            resync.insert(connector)
            return
        }
        syncing.insert(connector)
        syncLoops[connector] = Task {
            repeat {
                resync.remove(connector)
                await sync(connector)
            } while resync.contains(connector) && !Task.isCancelled
            syncing.remove(connector)
            syncLoops[connector] = nil
        }
    }

    private func sync(_ connector: Connector.ID) async {
        await outboxStore.pass(connector)
        await warmSenders(connector)
        do {
            try mirrorDeliveredFolders(connector)
            if let inbox = inboxID(connector) {
                try await refresh(connector, folder: inbox)
            }
            for role in [FolderRole.drafts, .sent] {
                if let folder = folderID(connector, role: role) { try await refresh(connector, folder: folder) }
            }
        } catch {
            eventBus.emit(.syncFailed(connector, Self.syncHint(error, connector: connector)))
            return
        }
        startStoring(connector)
        eventBus.emit(.syncFinished(connector))
    }

    nonisolated static func syncHint(_ error: HubFailure, connector: Connector.ID) -> Hint {
        if case .provider(let value) = error { return value }
        return Hint(text: MessageTextKey.offline.rawValue, detail: String(describing: error), fixIn: .connector(connector))
    }

    private func mirrorDeliveredFolders(_ connector: Connector.ID) throws(HubFailure) {
        let prefix = connector + "/"
        let folders = access.stock(.mailboxes, as: Mailbox.self).items.filter { $0.connector == connector }.map {
            Folder(id: $0.id.replacingOccurrences(of: prefix, with: "", options: .anchored), name: $0.name,
                   role: FolderRole(rawValue: $0.role) ?? .other)
        }
        do {
            try replaceFolders(connector, folders)
        } catch {
            throw DeliveryEngine.hubFailure(error, connector: connector, access: access)
        }
        eventBus.emit(.foldersChanged(connector))
    }

    func inboxID(_ connector: Connector.ID) -> String? {
        folderID(connector, role: .inbox)
    }

    func folderID(_ connector: Connector.ID, role: FolderRole) -> String? {
        Self.folderID(database, connector, role: role)
    }

    private func header(_ connector: Connector.ID, messageID: String) -> String {
        let value = try? database.read { db in
            try String.fetchOne(db, sql: "SELECT messageIDHeader FROM mail_message WHERE inlet = ? AND id = ? LIMIT 1",
                                arguments: [connector, messageID])
        }
        return value.flatMap { $0 } ?? ""
    }

    private func replaceFolders(_ connector: Connector.ID, _ folders: [Folder]) throws {
        offerings[connector] = nil
        try database.write { db in
            let before = try String.fetchAll(db, sql: "SELECT id FROM mail_folder WHERE inlet = ?", arguments: [connector])
            let kept = Set(folders.map(\.id))
            if !kept.isEmpty {
                for gone in before where !kept.contains(gone) {
                    try db.execute(sql: "DELETE FROM mail_message WHERE inlet = ? AND folder = ?", arguments: [connector, gone])
                    try db.execute(sql: "DELETE FROM mail_sync WHERE inlet = ? AND folder = ?", arguments: [connector, gone])
                    for key in [Self.historyKey(gone), Self.validityKey(gone), Self.reachKey(gone), Self.olderKey(gone),
                                Self.refusedKey(gone), Self.countKey(gone)] {
                        try db.execute(sql: "DELETE FROM mail_cursor WHERE inlet = ? AND key = ?", arguments: [connector, key])
                    }
                }
            }
            try db.execute(sql: "DELETE FROM mail_folder WHERE inlet = ?", arguments: [connector])
            try Self.dropOrphanBodies(db, connector: connector)
            for (index, folder) in folders.enumerated() {
                try db.execute(sql: "INSERT OR REPLACE INTO mail_folder (inlet, id, name, role, position) VALUES (?, ?, ?, ?, ?)",
                               arguments: [connector, folder.id, folder.name, folder.role.rawValue, index])
            }
        }
        attachments.sweep(connector)
    }

    @discardableResult
    private func remove(_ connector: Connector.ID, messageID: String, folder: String?) throws -> [String] {
        markDirty(connector, messageID)
        let folders = try database.write { db in
            var sql = "SELECT folder FROM mail_message WHERE inlet = ? AND id = ?"
            var arguments: StatementArguments = [connector, messageID]
            if let folder {
                sql += " AND folder = ?"
                arguments += [folder]
            }
            let folders = try String.fetchAll(db, sql: sql, arguments: arguments)
            try db.execute(sql: sql.replacingOccurrences(of: "SELECT folder", with: "DELETE"), arguments: arguments)
            try Self.dropOrphanBodies(db, connector: connector, ids: [messageID])
            return folders
        }
        attachments.sweep(connector)
        return folders
    }

    func markDirty(_ connector: Connector.ID, _ messageID: String) {
        guard running[connector, default: 0] > 0 else { return }
        dirty[connector, default: []].insert(messageID)
    }

    private func apply(_ connector: Connector.ID, messageID: String, add: Set<Flag>, remove: Set<Flag>) throws {
        markDirty(connector, messageID)
        try database.write { db in
            let rows = try Row.fetchAll(db, sql: "SELECT folder, flags FROM mail_message WHERE inlet = ? AND id = ?",
                                        arguments: [connector, messageID])
            for row in rows {
                var flags = Self.flags(row["flags"])
                flags.formUnion(add)
                flags.subtract(remove)
                try db.execute(sql: "UPDATE mail_message SET flags = ?, seen = ? WHERE inlet = ? AND folder = ? AND id = ?",
                               arguments: [Self.encode(flags), flags.contains(.seen) ? 1 : 0, connector, row["folder"] as String, messageID])
            }
        }
    }

    nonisolated static func stamp(_ db: Database, connector: Connector.ID, folder: String, at date: Date) throws {
        try db.execute(sql: "INSERT OR REPLACE INTO mail_sync (inlet, folder, at) VALUES (?, ?, ?)",
                       arguments: [connector, folder, date.timeIntervalSince1970])
    }

    nonisolated static func insert(_ db: Database, connector: Connector.ID, folder: String, _ m: MessageSummary) throws {
        try db.execute(sql: """
            INSERT OR REPLACE INTO mail_message
            (inlet, folder, id, position, thread, subject, sender, fromRaw, toRaw, ccRaw, bccRaw, replyToRaw, snippet, receivedAt, flags, seen, folderIDs, attachmentCount, messageIDHeader, attachments)
            VALUES (?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            arguments: [connector, folder, m.id, m.threadID, m.subject, m.from, m.fromRaw, m.toRaw, m.ccRaw, m.bccRaw, m.replyToRaw, m.snippet,
                        m.receivedAt?.timeIntervalSince1970, encode(m.flags), m.flags.contains(.seen) ? 1 : 0,
                        m.folderIDs.joined(separator: "\n"), m.attachmentCount, m.messageIDHeader,
                        try JSONEncoder().encode(m.attachments)])
    }

    nonisolated static func summary(_ row: Row) -> MessageSummary {
        let received: Double? = row["receivedAt"]
        let ids: String = row["folderIDs"]
        let stored: Data? = row["attachments"]
        let attachments = stored.flatMap { try? JSONDecoder().decode([AttachmentInfo].self, from: $0) } ?? []
        return MessageSummary(
            id: row["id"], threadID: row["thread"], subject: row["subject"], from: row["sender"], fromRaw: row["fromRaw"],
            toRaw: row["toRaw"], ccRaw: row["ccRaw"], bccRaw: row["bccRaw"], replyToRaw: row["replyToRaw"], snippet: row["snippet"],
            receivedAt: received.map { Date(timeIntervalSince1970: $0) }, flags: flags(row["flags"]),
            folderIDs: ids.isEmpty ? [] : ids.components(separatedBy: "\n"), attachmentCount: row["attachmentCount"],
            attachments: attachments, messageIDHeader: row["messageIDHeader"])
    }

    nonisolated static func encode(_ flags: Set<Flag>) -> String {
        flags.map(\.rawValue).sorted().joined(separator: ",")
    }

    nonisolated static func flags(_ text: String) -> Set<Flag> {
        Set(text.split(separator: ",").compactMap { Flag(rawValue: String($0)) })
    }
}
