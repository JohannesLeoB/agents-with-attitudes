import Core
import Foundation
import GRDB
import Hub
import Storage

struct PendingDraftDelete: Codable, Equatable {
    var connector: Connector.ID
    var id: String

    private enum CodingKeys: String, CodingKey {
        case id
        case connector = "inlet"
    }
}

@MainActor
public final class OutboxStore: OutboxPort {
    private let access: any AccessPort
    let database: SQLiteStore
    private let events: Broadcast<MailboxEvent>
    weak var mirror: MailboxStore?
    private var items: [OutboxItem]
    private var unsaved: Set<OutboxItem.ID> = []
    private var unremoved: Set<OutboxItem.ID> = []
    private var unmarked: Set<OutboxItem.ID> = []
    private var unkept: [UUID: KeptDraft] = [:]
    private var undropped: Set<UUID> = []
    private var unstoredDeletes: [PendingDraftDelete] = []
    private var sentRowsStale = false
    private let clock: @Sendable () -> Date
    private var timer: Task<Void, Never>?

    public init(access: any AccessPort, database: SQLiteStore, events: Broadcast<MailboxEvent>,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.access = access
        self.database = database
        self.events = events
        self.clock = clock
        items = Self.load(database)
        sentRowsStale = !Self.clearSent(database)
        let now = clock()
        for index in items.indices {
            guard case .planned(let date) = items[index].state, date <= now else { continue }
            items[index].miss()
            persist(items[index].id)
        }
        arm()
    }

    public var outbox: [OutboxItem] { items }

    public var unsavedCount: Int { unsaved.count + unmarked.count + unkept.count + undropped.count + unstoredDeletes.count + (sentRowsStale ? 1 : 0) }

    public func resave() {
        flush()
        events.emit(.outboxChanged)
    }

    public func saveDraft(_ connector: Connector.ID, _ draft: Draft, replacing previous: SavedDraft?) async throws(HubFailure) -> SavedDraft {
        let target = MailboxStore.folderID(database, connector, role: .drafts)
        let saved = try await perform(connector) { try await $0.saveDraft(draft, replacing: previous?.id, into: target) }
        if let target { mirrorDraft(saved, of: draft, replacing: previous?.mirrorID, connector: connector, folder: target) }
        return saved
    }

    public func loadDraft(_ connector: Connector.ID, messageID: String) async throws(HubFailure) -> StoredDraft {
        try await perform(connector) { try await $0.fetchDraft(messageID: messageID) }
    }

    public func deleteDraft(_ connector: Connector.ID, draftID: String) async throws(HubFailure) {
        try await perform(connector) { try await $0.deleteDraft(id: draftID) }
    }

    public func abandonDraft(_ connector: Connector.ID, draftID: String) async {
        do {
            try await deleteDraft(connector, draftID: draftID)
        } catch {
            remember(PendingDraftDelete(connector: connector, id: draftID))
        }
    }

    public func retryPendingDeletes() async {
        guard let stored = try? pendingDeletes() else { return }
        let held = unstoredDeletes
        let pending = stored + held.filter { !stored.contains($0) }
        guard !pending.isEmpty else { return }
        var remaining: [PendingDraftDelete] = []
        for entry in pending {
            do {
                try await deleteDraft(entry.connector, draftID: entry.id)
            } catch {
                if Self.isGone(error) { continue }
                remaining.append(entry)
            }
        }
        let next = remaining + unstoredDeletes.filter { !held.contains($0) && !remaining.contains($0) }
        guard next != stored else {
            unstoredDeletes = []
            return
        }
        unstoredDeletes = storePending(next) ? [] : next
    }

    private static func isGone(_ error: any Error) -> Bool {
        guard case HubFailure.provider(let hint) = error, let original = hint.original else { return false }
        return original.status == 404 || original.code?.hasPrefix("messageNotFound") == true
    }

    private func pendingDeletes() throws -> [PendingDraftDelete] {
        try SettingStore(database: database).value(Self.pendingKey, as: [PendingDraftDelete].self) ?? []
    }

    private func storePending(_ entries: [PendingDraftDelete]) -> Bool {
        do {
            try SettingStore(database: database).store(entries, forKey: Self.pendingKey)
            return true
        } catch {
            Log.failure("PendingDeletesUnsaved", detail: String(describing: error))
            return false
        }
    }

    private func remember(_ entry: PendingDraftDelete) {
        if !unstoredDeletes.contains(entry) { unstoredDeletes.append(entry) }
        storeDeletes()
        events.emit(.outboxChanged)
    }

    private func storeDeletes() {
        guard !unstoredDeletes.isEmpty, var entries = try? pendingDeletes() else { return }
        for entry in unstoredDeletes where !entries.contains(entry) { entries.append(entry) }
        if storePending(entries) { unstoredDeletes = [] }
    }

    private static let pendingKey = AppIdentity.mailPendingDraftDeletesKey

    public func send(_ connector: Connector.ID, _ draft: Draft) async -> SendOutcome {
        await submit(OutboxItem(connector: connector, draft: draft))
    }

    public func sendDraft(_ connector: Connector.ID, draftID: String, mirrorID: String?, _ draft: Draft) async -> SendOutcome {
        var item = OutboxItem(connector: connector, draft: draft, draftID: draftID)
        item.mirrorID = mirrorID
        return await submit(item)
    }

    public func resend(_ id: OutboxItem.ID, _ draft: Draft, draftID: String?) async -> SendOutcome? {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].state.needsAttention else { return nil }
        let old = items[index]
        items[index] = OutboxItem(id: id, connector: old.connector, draft: draft, messageID: old.messageID,
                                  draftID: draftID ?? old.draftID, mirrorID: old.mirrorID, state: .waiting,
                                  attempts: old.attempts)
        await retry(id, byUser: true)
        return items.contains { $0.id == id } ? .queued(id) : .sent
    }

    public func confirm(_ id: OutboxItem.ID) async {
        guard let index = items.firstIndex(where: { $0.id == id }), case .unverified = items[index].state else { return }
        items[index].wait()
        await retry(id, byUser: true, verify: false)
    }

    @discardableResult
    public func discard(_ id: OutboxItem.ID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return true }
        guard !items[index].state.inFlight else { return false }
        items.remove(at: index)
        unsaved.remove(id)
        do {
            try delete(id)
            unremoved.remove(id)
        } catch {
            unremoved.insert(id)
        }
        arm()
        events.emit(.outboxChanged)
        return true
    }

    public func plan(_ connector: Connector.ID, _ draft: Draft, draftID: String?, mirrorID: String?, at date: Date) -> OutboxItem.ID {
        var item = OutboxItem(connector: connector, draft: draft, draftID: draftID)
        item.mirrorID = mirrorID
        item.plan(at: date)
        store(item)
        arm()
        return item.id
    }

    public func sendNow(_ id: OutboxItem.ID) async -> SendOutcome? {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].state.plannedAt != nil else { return nil }
        items[index].wait()
        await retry(id, byUser: true, verify: false)
        arm()
        return items.contains { $0.id == id } ? .queued(id) : .sent
    }

    public func unplan(_ id: OutboxItem.ID) -> OutboxItem? {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].state.plannedAt != nil else { return nil }
        let item = items.remove(at: index)
        unsaved.remove(id)
        do {
            try delete(id)
            unremoved.remove(id)
        } catch {
            unremoved.insert(id)
        }
        arm()
        events.emit(.outboxChanged)
        return item
    }

    private func arm() {
        timer?.cancel()
        let planned = items.compactMap { item -> Date? in
            if case .planned(let date) = item.state { return date }
            return nil
        }
        guard let next = planned.min() else {
            timer = nil
            return
        }
        let wait = max(0, next.timeIntervalSince(clock()))
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.timer = nil
            await self.due()
        }
    }

    func due() async {
        let now = clock()
        let ready = items.filter { item in
            if case .planned(let date) = item.state { return date <= now }
            return false
        }.map(\.id)
        for id in ready { _ = await sendNow(id) }
        arm()
    }

    public func revise(_ id: OutboxItem.ID, _ draft: Draft) {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].state == .waiting else { return }
        let old = items[index]
        items[index] = OutboxItem(id: id, connector: old.connector, draft: draft, messageID: old.messageID, draftID: old.draftID,
                                  mirrorID: old.mirrorID, state: .waiting, attempts: old.attempts)
        persist(id)
    }

    func pass(_ connector: Connector.ID) async {
        flush()
        for item in items where item.state == .waiting && item.connector == connector {
            await retry(item.id)
        }
    }

    func forget(_ connector: Connector.ID) -> Bool {
        let before = items.count
        items.removeAll { $0.connector == connector }
        return items.count != before
    }

    private func perform<T>(_ connector: Connector.ID, _ work: (any MailTransportPort) async throws -> T) async throws(HubFailure) -> T {
        try await MailFailureEngine.perform(connector, access: access, (any MailTransportPort).self, work)
    }

    private func submit(_ queued: OutboxItem) async -> SendOutcome {
        var item = queued
        let connector = queued.connector
        switch await DeliveryEngine.deliver(&item, verify: false, byUser: false, access: access,
                                            folder: { MailboxStore.folderID(self.database, connector, role: $0) },
                                            stored: recorder(connector), leftover: leftover(connector), unfiled: unfiled(connector)) {
        case .sent:
            dropSent(connector, item.mirrorID)
            return .sent
        case .transient:
            store(item)
            return .queued(item.id)
        case .rejected(let hint):
            var failed = item
            failed.startSending()
            failed.fail(hint)
            store(failed)
            return .queued(item.id)
        case .unverified(let hint):
            var unchecked = item
            unchecked.startSending()
            unchecked.unverify(hint)
            store(unchecked)
            return .queued(item.id)
        }
    }

    private func retry(_ id: OutboxItem.ID, byUser: Bool = false, verify: Bool = true) async {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].state == .waiting else { return }
        if verify { items[index].startChecking() } else { items[index].startSending() }
        var item = items[index]
        let connector = item.connector
        events.emit(.outboxChanged)
        let result = await DeliveryEngine.deliver(&item, verify: verify, byUser: byUser, access: access,
                                                  folder: { MailboxStore.folderID(self.database, connector, role: $0) },
                                                  checked: {
            guard let now = items.firstIndex(where: { $0.id == id }) else { return }
            items[now].proceed()
            events.emit(.outboxChanged)
        }, stored: recorder(connector), leftover: leftover(connector), unfiled: unfiled(connector))
        guard let current = items.firstIndex(where: { $0.id == id }) else { return }
        items[current].draftID = item.draftID
        items[current].mirrorID = item.mirrorID
        switch result {
        case .sent:
            dropSent(connector, item.mirrorID)
            items.remove(at: current)
            unsaved.remove(id)
            finish(id)
        case .transient:
            items[current].wait()
            persist(id)
        case .rejected(let hint):
            items[current].fail(hint)
            persist(id)
        case .unverified(let hint):
            items[current].unverify(hint)
            persist(id)
        }
        events.emit(.outboxChanged)
    }

    private func leftover(_ connector: Connector.ID) -> (String) -> Void {
        { [weak self] id in self?.remember(PendingDraftDelete(connector: connector, id: id)) }
    }

    private func unfiled(_ connector: Connector.ID) -> (Hint) -> Void {
        { [weak self] hint in self?.events.emit(.sentCopyFailed(connector, hint)) }
    }

    private func recorder(_ connector: Connector.ID) -> (SavedDraft, Draft, String?) -> Void {
        { [weak self] saved, draft, previous in
            guard let self else { return }
            if let old = saved.leftover { remember(PendingDraftDelete(connector: connector, id: old)) }
            guard let target = MailboxStore.folderID(database, connector, role: .drafts) else { return }
            mirrorDraft(saved, of: draft, replacing: previous, connector: connector, folder: target)
        }
    }

    private func mirrorDraft(_ saved: SavedDraft, of draft: Draft, replacing previous: String?, connector: Connector.ID, folder: String) {
        guard let mirror else { return }
        do {
            try mirror.record(saved, of: draft, replacing: previous, connector: connector, folder: folder)
        } catch {
            Log.failure("DraftMirrorUnrecorded", detail: String(describing: error))
            Task { [weak mirror] in
                do {
                    try await mirror?.refresh(connector, folder: folder)
                } catch {
                    Log.failure("DraftMirrorUnrefreshed", detail: String(describing: error))
                }
            }
        }
    }

    private func dropSent(_ connector: Connector.ID, _ mirrorID: String?) {
        guard let mirrorID, let target = MailboxStore.folderID(database, connector, role: .drafts) else { return }
        try? mirror?.drop(connector, target, ids: [mirrorID])
        mirror?.announceChange(connector, target)
    }

    private func store(_ item: OutboxItem) {
        items.append(item)
        persist(item.id)
        events.emit(.outboxChanged)
    }

    private func flush() {
        for id in unremoved where (try? delete(id)) != nil {
            unremoved.remove(id)
            unmarked.remove(id)
        }
        for id in unmarked where markSent(id) { unmarked.remove(id) }
        for id in unsaved { persist(id) }
        for kept in unkept.values { keep(kept) }
        for id in undropped { dropKept(id) }
        storeDeletes()
        if sentRowsStale { sentRowsStale = !Self.clearSent(database) }
    }

    private func persist(_ id: OutboxItem.ID) {
        guard let item = items.first(where: { $0.id == id }) else {
            unsaved.remove(id)
            return
        }
        do {
            try save(item)
            unsaved.remove(id)
        } catch {
            unsaved.insert(id)
        }
    }

    private func finish(_ id: OutboxItem.ID) {
        do {
            try delete(id)
            unremoved.remove(id)
        } catch {
            unremoved.insert(id)
            if !markSent(id) { unmarked.insert(id) }
        }
    }

    private func markSent(_ id: OutboxItem.ID) -> Bool {
        do {
            try database.write { db in
                try db.execute(sql: "UPDATE mail_outbox SET state = 'sent' WHERE id = ?", arguments: [id.uuidString])
            }
            return true
        } catch {
            return false
        }
    }

    nonisolated private static func clearSent(_ database: SQLiteStore) -> Bool {
        do {
            try database.write { db in
                try db.execute(sql: "DELETE FROM mail_outbox WHERE state = 'sent'")
            }
            return true
        } catch {
            return false
        }
    }

    private func save(_ item: OutboxItem) throws {
        let draft = try JSONEncoder().encode(item.draft)
        var name = "waiting"
        var hint: Data?
        let sendAt = item.state.plannedAt?.timeIntervalSince1970
        switch item.state {
        case .failed(let value):
            name = "failed"
            hint = try JSONEncoder().encode(value)
        case .unverified(let value):
            name = "unverified"
            hint = try JSONEncoder().encode(value)
        case .planned:
            name = "planned"
        case .missed:
            name = "missed"
        case .waiting, .checking, .sending:
            break
        }
        let id = item.id.uuidString
        let connector = item.connector
        let attempts = item.attempts
        let draftID = item.draftID
        let messageID = item.messageID
        let mirrorID = item.mirrorID
        let state = name
        let hintData = hint
        try database.write { db in
            let position = try Int.fetchOne(db, sql: "SELECT position FROM mail_outbox WHERE id = ?", arguments: [id])
                ?? ((try Int.fetchOne(db, sql: "SELECT MAX(position) FROM mail_outbox") ?? -1) + 1)
            try db.execute(sql: "INSERT OR REPLACE INTO mail_outbox (id, inlet, draft, state, hint, attempts, position, draftID, messageID, sendAt, mirrorID) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                           arguments: [id, connector, draft, state, hintData, attempts, position, draftID, messageID, sendAt, mirrorID])
        }
    }

    private func delete(_ id: OutboxItem.ID) throws {
        try database.write { db in
            try db.execute(sql: "DELETE FROM mail_outbox WHERE id = ?", arguments: [id.uuidString])
        }
    }

    private static func load(_ database: SQLiteStore) -> [OutboxItem] {
        (try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM mail_outbox WHERE state != 'sent' ORDER BY position").compactMap(item)
        }) ?? []
    }

    nonisolated private static func item(_ row: Row) -> OutboxItem? {
        guard let id = UUID(uuidString: row["id"]),
              let draft = try? JSONDecoder().decode(Draft.self, from: row["draft"] as Data) else { return nil }
        var state = OutboxState.waiting
        let name: String = row["state"]
        if name == "failed" || name == "unverified" {
            let hint = (row["hint"] as Data?).flatMap { try? JSONDecoder().decode(Hint.self, from: $0) }
                ?? Hint(text: MessageTextKey.failed.rawValue)
            state = name == "failed" ? .failed(hint) : .unverified(hint)
        } else if name == "planned" || name == "missed", let seconds = row["sendAt"] as Double? {
            let date = Date(timeIntervalSince1970: seconds)
            state = name == "planned" ? .planned(date) : .missed(date)
        }
        let stored: String = row["messageID"]
        return OutboxItem(id: id, connector: row["inlet"], draft: draft,
                          messageID: stored.isEmpty ? UUID().uuidString.lowercased() : stored,
                          draftID: row["draftID"], mirrorID: row["mirrorID"], state: state, attempts: row["attempts"])
    }
}

extension OutboxStore {
    public var keptDrafts: [KeptDraft] {
        (try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM mail_draft ORDER BY updatedAt").compactMap(Self.kept)
        }) ?? []
    }

    public func keep(_ kept: KeptDraft) {
        guard let data = try? JSONEncoder().encode(kept.draft) else {
            unkept[kept.id] = kept
            return
        }
        let id = kept.id.uuidString
        let connector = kept.connector
        let remoteID = kept.remoteID
        let mirrorID = kept.mirrorID
        let at = kept.updatedAt.timeIntervalSince1970
        do {
            try database.write { db in
                try db.execute(sql: "INSERT OR REPLACE INTO mail_draft (id, inlet, draft, remoteID, mirrorID, updatedAt) VALUES (?, ?, ?, ?, ?, ?)",
                               arguments: [id, connector, data, remoteID, mirrorID, at])
            }
            unkept[kept.id] = nil
        } catch {
            unkept[kept.id] = kept
            events.emit(.outboxChanged)
        }
    }

    public func dropKept(_ id: UUID) {
        let key = id.uuidString
        unkept[id] = nil
        do {
            try database.write { db in
                try db.execute(sql: "DELETE FROM mail_draft WHERE id = ?", arguments: [key])
            }
            undropped.remove(id)
        } catch {
            undropped.insert(id)
            events.emit(.outboxChanged)
        }
    }

    nonisolated private static func kept(_ row: Row) -> KeptDraft? {
        guard let id = UUID(uuidString: row["id"]),
              let draft = try? JSONDecoder().decode(Draft.self, from: row["draft"] as Data) else { return nil }
        return KeptDraft(id: id, connector: row["inlet"], draft: draft, remoteID: row["remoteID"], mirrorID: row["mirrorID"],
                         updatedAt: Date(timeIntervalSince1970: row["updatedAt"]))
    }
}
