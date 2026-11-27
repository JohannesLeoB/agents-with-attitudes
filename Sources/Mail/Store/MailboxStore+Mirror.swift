import Core
import Foundation
import GRDB
import Hub
import Storage

extension MailboxStore {
    nonisolated static func key(_ connector: Connector.ID, _ folder: String) -> String {
        connector + "\n" + folder
    }

    nonisolated static func historyKey(_ folder: String) -> String {
        "history\n" + folder
    }

    nonisolated static func validityKey(_ folder: String) -> String {
        "validity\n" + folder
    }

    nonisolated static func reachKey(_ folder: String) -> String {
        "reach\n" + folder
    }

    nonisolated static func olderKey(_ folder: String) -> String {
        "older\n" + folder
    }

    nonisolated static func spanKey(_ folder: String) -> String {
        "span\n" + folder
    }

    nonisolated static func refusedKey(_ folder: String) -> String {
        "refused\n" + folder
    }

    nonisolated static func countKey(_ folder: String) -> String {
        "unseen\n" + folder
    }

    func offering(_ connector: Connector.ID) -> MailOffering? {
        if let cached = offerings[connector] { return cached }
        guard let transport = try? transport(connector) else { return nil }
        let everywhere = (transport as? any EverywhereSearchPort)?.offersEverywhere(in: folders(connector)) ?? false
        let made = MailOffering(ranges: MirrorEngine.ranges(transport), everywhere: everywhere)
        offerings[connector] = made
        return made
    }

    public func ranges(_ connector: Connector.ID) -> [MailboxRange] {
        offering(connector)?.ranges ?? []
    }

    public func canLoadOlder(_ connector: Connector.ID, folder: String) -> Bool {
        guard folder != Folder.starredID, !ranges(connector).isEmpty else { return false }
        let key = Self.key(connector, folder)
        if let known = olderOffered[key] { return known }
        let stored = cursor(connector, Self.olderKey(folder)) == "1"
        olderOffered[key] = stored
        return stored
    }

    public func refresh(_ connector: Connector.ID, folder: String) async throws(HubFailure) {
        if folder == Folder.starredID { return }
        try await run(connector, folder, older: false, own: false)
    }

    public func loadOlder(_ connector: Connector.ID, folder: String) async throws(HubFailure) {
        guard canLoadOlder(connector, folder: folder) else { return }
        try await run(connector, folder, older: true, own: true)
    }

    public func rangeChanged(_ connector: Connector.ID) async {
        clearRange(connector)
        olderOffered = olderOffered.filter { !$0.key.hasPrefix(connector + "\n") }
        var failure: HubFailure?
        for folder in syncedFolders(connector) {
            do {
                try await run(connector, folder, older: false, own: true, narrowed: true)
            } catch {
                failure = failure ?? error
            }
        }
        if let failure { eventBus.emit(.syncFailed(connector, Self.syncHint(failure, connector: connector))) }
        startStoring(connector)
    }

    func run(_ connector: Connector.ID, _ folder: String, older: Bool, own: Bool, narrowed: Bool = false) async throws(HubFailure) {
        let key = Self.key(connector, folder)
        if !older, !own, let existing = passes[key] {
            let follow = followUps[key] ?? followUp(connector, folder, after: existing)
            return try await follow.value.get()
        }
        while let existing = passes[key] { _ = await existing.value }
        try await start(connector, folder, older: older, narrowed: narrowed).value.get()
    }

    private func start(_ connector: Connector.ID, _ folder: String, older: Bool, narrowed: Bool) -> Task<Result<Void, HubFailure>, Never> {
        let task = Task { await self.execute(connector, folder, older: older, narrowed: narrowed) }
        passes[Self.key(connector, folder)] = task
        return task
    }

    private func followUp(_ connector: Connector.ID, _ folder: String, after existing: Task<Result<Void, HubFailure>, Never>)
        -> Task<Result<Void, HubFailure>, Never> {
        let key = Self.key(connector, folder)
        let task = Task { () -> Result<Void, HubFailure> in
            _ = await existing.value
            self.followUps[key] = nil
            guard !Task.isCancelled else { return .success(()) }
            if let running = self.passes[key] { return await running.value }
            return await self.start(connector, folder, older: false, narrowed: false).value
        }
        followUps[key] = task
        return task
    }

    private func execute(_ connector: Connector.ID, _ folder: String, older: Bool, narrowed: Bool) async -> Result<Void, HubFailure> {
        running[connector, default: 0] += 1
        let outcome = await access.track(connector, .mail) { reporter -> Result<Void, HubFailure> in
            do throws(HubFailure) {
                try await self.pass(connector, folder, older: older, narrowed: narrowed, reporter: reporter)
                await self.expire(connector, folder)
                return .success(())
            } catch {
                return .failure(error)
            }
        }
        running[connector, default: 1] -= 1
        if running[connector] == 0 {
            running[connector] = nil
            dirty[connector] = nil
            fetched[connector] = nil
        }
        passes[Self.key(connector, folder)] = nil
        if Task.isCancelled, case .failure = outcome { return .success(()) }
        return outcome
    }

    private func expire(_ connector: Connector.ID, _ folder: String) async {
        guard folder == inboxID(connector), let port = (try? transport(connector)) as? any ServerCopyPort else { return }
        let policy = serverCopy(connector)
        guard policy != .keep else { return }
        try? await port.expire(policy, now: now())
    }

    private func pass(_ connector: Connector.ID, _ folder: String, older: Bool, narrowed: Bool, reporter: SyncReporter) async throws(HubFailure) {
        let transport = try transport(connector)
        guard let mirror = transport as? any MirrorPort, !mirror.ranges.isEmpty else {
            throw HubFailure.capabilityMissing(connector, .mail)
        }
        defer { endProgress(connector, folder) }
        let wanted = range(connector).resolved(in: mirror.ranges)
        let hadSync = lastSync(connector, folder: folder) != nil
        let since = older ? nil : MirrorEngine.cutoff(wanted, reach: reach(connector, folder), now: now())
        let limit = older ? storedIDs(connector, folder).count + MirrorEngine.olderStep : nil
        let storedHistory = cursor(connector, Self.historyKey(folder))
        let spanned = cursor(connector, Self.spanKey(folder)) == wanted.rawValue
        let revisit = storedHistory != nil && hadSync && !older && !narrowed && spanned && cursor(connector, Self.refusedKey(folder)) == nil
        var history = storedHistory
        if storedHistory == nil || revisit {
            let current = try await remote(connector) { try await mirror.startCursor() }
            if revisit, let current, current == storedHistory {
                try write(connector) { try self.upsert(connector, folder, []) }
                await storeCount(connector, folder, transport)
                announceChange(connector, folder)
                return
            }
            history = storedHistory ?? current
        }
        let listing = try await remote(connector) { try await mirror.listIDs(folderID: folder, since: since, limit: limit) }
        guard !Task.isCancelled else { return }
        let stored = storedIDs(connector, folder)
        let plan = MirrorEngine.plan(stored: stored, listed: listing.ids)
        let known = cursor(connector, Self.validityKey(folder))
        let changed = known != nil && listing.validity != nil && listing.validity != known
        let newest = newestDate(connector, folder)
        var fresh = 0
        var added = 0
        let missing = mirror.fillsPreviews ? unpreviewedIDs(connector, folder) : []
        let fetching = plan.unknown + listing.ids.filter { missing.contains($0) }
        var done = 0
        if !fetching.isEmpty { setProgress(connector, folder, SyncProgress(done: 0, total: fetching.count), reporter: reporter) }
        for chunk in MirrorEngine.chunks(fetching, size: MirrorEngine.chunkSize) {
            let found = try await remote(connector) { try await mirror.fetchSummaries(folderID: folder, ids: chunk) }
            guard !Task.isCancelled else { return }
            let kept = found.filter { !isDirty(connector, $0.id) }
            try write(connector) { try self.upsert(connector, folder, kept) }
            added += kept.count
            fresh += MirrorEngine.newerThan(kept, newest: newest)
            done += chunk.count
            announceChange(connector, folder)
            setProgress(connector, folder, SyncProgress(done: done, total: fetching.count), reporter: reporter)
        }
        let marked = cursor(connector, Self.refusedKey(folder))
        if let reason = MirrorEngine.refusal(plan: plan, stored: stored.count, added: added, validityChanged: changed,
                                             narrowed: narrowed, confirmedEmpty: marked == MirrorEngine.Refusal.emptyListing.rawValue) {
            if marked != reason.rawValue {
                try write(connector) { try self.setCursor(connector, Self.refusedKey(folder), reason.rawValue) }
                eventBus.emit(.refused(connector, folder: folder))
            }
            return
        }
        if marked != nil { try write(connector) { try self.clearCursor(connector, Self.refusedKey(folder)) } }
        guard !Task.isCancelled else { return }
        let removable = plan.gone.filter { !isDirty(connector, $0) }
        if !removable.isEmpty {
            try write(connector) { try self.drop(connector, folder, ids: removable) }
            announceChange(connector, folder)
        }
        if let validity = listing.validity, validity != known {
            try write(connector) { try self.setCursor(connector, Self.validityKey(folder), validity) }
        }
        let present = storedIDs(connector, folder)
        let flagged = listing.ids.filter { present.contains($0) }
        let anchor = history
        let refreshed = try await remote(connector) { try await mirror.refreshFlags(folderID: folder, known: flagged, cursor: anchor) }
        guard !Task.isCancelled else { return }
        try write(connector) {
            try self.applyFlags(connector, folder, refreshed.flags)
            if let next = refreshed.cursor { try self.setCursor(connector, Self.historyKey(folder), next) }
            try self.upsert(connector, folder, [])
            try self.setCursor(connector, Self.olderKey(folder), listing.hasOlder ? "1" : "0")
            if !older { try self.setCursor(connector, Self.spanKey(folder), wanted.rawValue) }
        }
        olderOffered[Self.key(connector, folder)] = listing.hasOlder
        if older, wanted != .all, let oldest = oldestDate(connector, folder) {
            try write(connector) { try self.setCursor(connector, Self.reachKey(folder), String(oldest.timeIntervalSince1970)) }
        }
        await storeCount(connector, folder, transport)
        announceChange(connector, folder)
        if hadSync, fresh > 0, folder == inboxID(connector) { eventBus.emit(.mailArrived(connector, count: fresh)) }
    }

    func isDirty(_ connector: Connector.ID, _ messageID: String) -> Bool {
        dirty[connector]?.contains(messageID) ?? false
    }

    func storedIDs(_ connector: Connector.ID, _ folder: String) -> Set<String> {
        let ids = (try? database.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM mail_message WHERE inlet = ? AND folder = ?", arguments: [connector, folder])
        }) ?? []
        return Set(ids)
    }

    func unpreviewedIDs(_ connector: Connector.ID, _ folder: String) -> Set<String> {
        let ids = (try? database.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM mail_message WHERE inlet = ? AND folder = ? AND snippet = '' AND previewed = 0", arguments: [connector, folder])
        }) ?? []
        return Set(ids)
    }

    func newestDate(_ connector: Connector.ID, _ folder: String) -> Date? {
        bound("MAX", connector, folder)
    }

    func oldestDate(_ connector: Connector.ID, _ folder: String) -> Date? {
        bound("MIN", connector, folder)
    }

    private func bound(_ function: String, _ connector: Connector.ID, _ folder: String) -> Date? {
        let value = try? database.read { db in
            try Double.fetchOne(db, sql: "SELECT \(function)(receivedAt) FROM mail_message WHERE inlet = ? AND folder = ? AND receivedAt >= ?",
                                arguments: [connector, folder, MailboxRange.earliest.timeIntervalSince1970])
        }
        return value.flatMap { $0 }.map { Date(timeIntervalSince1970: $0) }
    }

    func syncedFolders(_ connector: Connector.ID) -> [String] {
        let all = (try? database.read { db in
            try String.fetchAll(db, sql: "SELECT folder FROM mail_sync WHERE inlet = ?", arguments: [connector])
        }) ?? []
        let inbox = inboxID(connector)
        return all.filter { $0 == inbox } + all.filter { $0 != inbox }.sorted()
    }

    func upsert(_ connector: Connector.ID, _ folder: String, _ messages: [MessageSummary]) throws {
        let date = now()
        try database.write { db in
            for message in messages { try Self.insert(db, connector: connector, folder: folder, message) }
            try Self.stamp(db, connector: connector, folder: folder, at: date)
        }
    }

    func drop(_ connector: Connector.ID, _ folder: String, ids: Set<String>) throws {
        try database.write { db in
            for chunk in MirrorEngine.chunks(ids.sorted(), size: MirrorEngine.dropSize) {
                let marks = Array(repeating: "?", count: chunk.count).joined(separator: ",")
                try db.execute(sql: "DELETE FROM mail_message WHERE inlet = ? AND folder = ? AND id IN (\(marks))",
                               arguments: StatementArguments([connector, folder] + chunk))
            }
            try Self.dropOrphanBodies(db, connector: connector, ids: Array(ids))
        }
        attachments.sweep(connector)
    }

    func record(_ saved: SavedDraft, of draft: Draft, replacing previous: String?, connector: Connector.ID, folder: String) throws {
        let replaced = previous.flatMap { $0 == saved.mirrorID ? nil : $0 }
        markDirty(connector, saved.mirrorID)
        if let replaced { markDirty(connector, replaced) }
        let account = access.configured(for: .mail).first { $0.id == connector }?.account ?? ""
        let date = now()
        try database.write { db in
            let thread = try replaced.flatMap {
                try String.fetchOne(db, sql: "SELECT thread FROM mail_message WHERE inlet = ? AND folder = ? AND id = ?",
                                    arguments: [connector, folder, $0])
            } ?? ""
            try Self.insert(db, connector: connector, folder: folder,
                            MirrorEngine.draftRow(saved.mirrorID, draft, folder: folder, account: account, thread: thread, at: date))
            guard let replaced else { return }
            try db.execute(sql: "DELETE FROM mail_message WHERE inlet = ? AND folder = ? AND id = ?", arguments: [connector, folder, replaced])
            try Self.dropOrphanBodies(db, connector: connector, ids: [replaced])
        }
        if replaced != nil { attachments.sweep(connector) }
        announceChange(connector, folder)
    }

    func applyFlags(_ connector: Connector.ID, _ folder: String, _ flags: [String: Set<Flag>]) throws {
        let current = dirty[connector] ?? []
        try database.write { db in
            for (id, set) in flags where !current.contains(id) {
                try db.execute(sql: "UPDATE mail_message SET flags = ?, seen = ? WHERE inlet = ? AND folder = ? AND id = ?",
                               arguments: [Self.encode(set), set.contains(.seen) ? 1 : 0, connector, folder, id])
            }
        }
    }

    func cursor(_ connector: Connector.ID, _ key: String) -> String? {
        let value = try? database.read { db in
            try String.fetchOne(db, sql: "SELECT value FROM mail_cursor WHERE inlet = ? AND key = ?", arguments: [connector, key])
        }
        return value.flatMap { $0 }
    }

    func setCursor(_ connector: Connector.ID, _ key: String, _ value: String) throws {
        try database.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO mail_cursor (inlet, key, value) VALUES (?, ?, ?)",
                           arguments: [connector, key, value])
        }
    }

    func reach(_ connector: Connector.ID, _ folder: String) -> Date? {
        cursor(connector, Self.reachKey(folder)).flatMap(Double.init).map { Date(timeIntervalSince1970: $0) }
    }

    func clearCursor(_ connector: Connector.ID, _ key: String) throws {
        try database.write { db in
            try db.execute(sql: "DELETE FROM mail_cursor WHERE inlet = ? AND key = ?", arguments: [connector, key])
        }
    }

    func clearRange(_ connector: Connector.ID) {
        try? database.write { db in
            try db.execute(sql: "DELETE FROM mail_cursor WHERE inlet = ? AND (key LIKE ? OR key LIKE ?)",
                           arguments: [connector, Self.reachKey("") + "%", Self.olderKey("") + "%"])
        }
    }
}

extension MailboxStore {
    private static let everywhereToken = "*"

    private static func searchable(_ folder: Folder) -> Bool {
        folder.role != .spam && folder.role != .trash && !folder.isLocal
    }

    public func canSearchEverywhere(_ connector: Connector.ID) -> Bool {
        guard let offering = offering(connector) else { return false }
        return offering.everywhere || folders(connector).filter(Self.searchable).count > 1
    }

    public func search(_ connector: Connector.ID, folder: String, query: String, scope: MailSearchScope,
                       continuation: SearchContinuation?) async throws(HubFailure) -> SearchPage {
        let transport = try transport(connector)
        switch scope {
        case .here where folder == Folder.starredID:
            return SearchPage(messages: starredMatches(connector, query: query))
        case .here:
            let page = try await list(transport, connector: connector, folder: folder, query: query,
                                      pageToken: continuation?.tokens[folder], size: MirrorEngine.pageSize)
            return SearchPage(messages: page.messages, continuation: page.nextPageToken.map { SearchContinuation(tokens: [folder: $0]) },
                              total: page.total)
        case .all:
            if offering(connector)?.everywhere == true, let everywhere = transport as? any EverywhereSearchPort {
                let token = continuation?.tokens[Self.everywhereToken]
                let page = try await remote(connector) {
                    try await everywhere.searchEverywhere(query: query, pageToken: token, maxResults: MirrorEngine.pageSize)
                }
                return SearchPage(messages: page.messages,
                                  continuation: page.nextPageToken.map { SearchContinuation(tokens: [Self.everywhereToken: $0]) },
                                  total: page.total)
            }
            return try await searchFolders(transport, connector: connector, query: query, continuation: continuation)
        }
    }

    private func searchFolders(_ transport: any MailTransportPort, connector: Connector.ID, query: String,
                               continuation: SearchContinuation?) async throws(HubFailure) -> SearchPage {
        let targets = folders(connector).filter { Self.searchable($0) && (continuation?.tokens[$0.id] != nil || continuation == nil) }
        var found: [MessageSummary] = []
        var tokens: [String: String] = [:]
        var skipped: [String] = []
        var totals: [Int] = []
        var failure: HubFailure?
        for target in targets {
            let token = continuation?.tokens[target.id].flatMap { $0.isEmpty ? nil : $0 }
            do {
                let page = try await list(transport, connector: connector, folder: target.id, query: query, pageToken: token,
                                          size: MirrorEngine.pageSize)
                found += page.messages
                if let next = page.nextPageToken { tokens[target.id] = next }
                if let total = page.total { totals.append(total) }
            } catch {
                failure = error
                skipped.append(target.id)
                tokens[target.id] = token ?? ""
            }
        }
        if let failure, skipped.count == targets.count { throw failure }
        var seen = Set<String>()
        let unique = found.filter { seen.insert($0.id).inserted }
        let total = skipped.isEmpty && totals.count == targets.count ? totals.reduce(0, +) : nil
        return SearchPage(messages: MirrorEngine.sorted(unique), continuation: tokens.isEmpty ? nil : SearchContinuation(tokens: tokens),
                          skipped: skipped, total: continuation == nil ? total : nil)
    }

    nonisolated static let matchClause = "(" + ["subject", "sender", "fromRaw", "toRaw", "ccRaw", "snippet"]
        .map { $0 + " LIKE ?2 ESCAPE '" + likeEscape + "'" }.joined(separator: " OR ") + ")"

    nonisolated static func matchPattern(_ query: String) -> String {
        let escaped = [likeEscape, "%", "_"].reduce(query) { $0.replacingOccurrences(of: $1, with: likeEscape + $1) }
        return "%" + escaped + "%"
    }

    nonisolated private static let likeEscape = "\\"

    public func searchLocal(_ connector: Connector.ID, query: String) -> [MessageSummary] {
        (try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM mail_message WHERE inlet = ?1 AND " + Self.matchClause + " GROUP BY id ORDER BY receivedAt DESC",
                             arguments: [connector, Self.matchPattern(query)]).map(Self.summary)
        }) ?? []
    }

    public func searchOpen(_ connector: Connector.ID, query: String, excluding folders: Set<String>) async -> [MessageSummary] {
        let database = database
        return await Task.detached { Self.queryOpen(database, connector: connector, query: query, excluding: folders) }.value
    }

    nonisolated private static func queryOpen(_ database: SQLiteStore, connector: Connector.ID, query: String,
                                              excluding folders: Set<String>) -> [MessageSummary] {
        let marks = Array(repeating: "?", count: folders.count).joined(separator: ",")
        return (try? database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM mail_message WHERE inlet = ?1 AND " + matchClause
                                 + " AND folder NOT IN (\(marks)) GROUP BY id ORDER BY receivedAt DESC",
                             arguments: StatementArguments([connector, matchPattern(query)] + folders.sorted()))
                .map(summary)
        }) ?? []
    }
}

extension MailboxStore {
    func unseenCount(_ connector: Connector.ID, folder: String) -> Int? {
        guard let text = cursor(connector, Self.countKey(folder)), let cached = CountEngine.decode(text) else { return nil }
        return CountEngine.shown(cached, local: localUnseen(connector, folder))
    }

    public func progress(_ connector: Connector.ID, folder: String) -> SyncProgress? {
        progresses[Self.key(connector, folder)]
    }

    func setProgress(_ connector: Connector.ID, _ folder: String, _ value: SyncProgress, reporter: SyncReporter) {
        progresses[Self.key(connector, folder)] = value
        let prefix = connector + "\n"
        let current = progresses.filter { $0.key.hasPrefix(prefix) }.values
        let finished = fetched[connector] ?? SyncProgress(done: 0, total: 0)
        reporter(done: finished.done + current.reduce(0) { $0 + $1.done }, total: finished.total + current.reduce(0) { $0 + $1.total })
        eventBus.emit(.progress(connector, folder: folder))
    }

    func endProgress(_ connector: Connector.ID, _ folder: String) {
        guard let ended = progresses.removeValue(forKey: Self.key(connector, folder)) else { return }
        let finished = fetched[connector] ?? SyncProgress(done: 0, total: 0)
        fetched[connector] = SyncProgress(done: finished.done + ended.done, total: finished.total + ended.total)
        eventBus.emit(.progress(connector, folder: folder))
    }

    func storeCount(_ connector: Connector.ID, _ folder: String, _ transport: any MailTransportPort) async {
        guard folder == inboxID(connector), let port = transport as? any UnseenCountPort, !Task.isCancelled,
              let count = try? await port.unseen(folderID: folder) else { return }
        let text = CountEngine.encode(count, local: localUnseen(connector, folder))
        try? setCursor(connector, Self.countKey(folder), text)
    }
}
