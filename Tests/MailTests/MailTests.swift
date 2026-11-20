import Core
import Design
import Foundation
import GRDB
@testable import Hub
import Shell
@testable import Storage
import XCTest
@testable import Mail

private final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func with<R>(_ body: (inout Value) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

private final class ScriptedStream: ByteStreamPort, @unchecked Sendable {
    private let incoming: Locked<[Data]>
    let sent = Locked<[Data]>([])
    private let reply: @Sendable (String) -> [String]

    init(greeting: [String], reply: @escaping @Sendable (String) -> [String]) {
        incoming = Locked(greeting.map { Data(($0 + "\r\n").utf8) })
        self.reply = reply
    }

    func receive() async throws -> Data {
        if let next = incoming.with({ $0.isEmpty ? nil : $0.removeFirst() }) { return next }
        throw MailFailure.connectionClosed
    }

    func send(_ data: Data) async throws {
        sent.with { $0.append(data) }
        let text = String(decoding: data, as: UTF8.self)
        for line in text.components(separatedBy: "\r\n") where !line.isEmpty {
            let answers = reply(line)
            incoming.with { queue in queue.append(contentsOf: answers.map { Data(($0 + "\r\n").utf8) }) }
        }
    }

    func upgradeToTLS() async throws {}

    func close() {}
}

private final class TransportDouble: MailTransportPort, PurgePort, MirrorPort, EverywhereSearchPort, UnseenCountPort, SenderPort, SentCopyPort, @unchecked Sendable {
    let counts = Locked<[String: FolderCount]>([:])
    let wasSentFailure = Locked<(any Error)?>(nil)
    let filed = Locked<[String?]>([])
    let calls = Locked<[String]>([])
    let failure = Locked<(any Error)?>(nil)
    let wasSentAnswer = Locked(false)
    let drafts = Locked<[String: Draft]>([:])
    let corpus = Locked<[String: [MessageSummary]]>([:])
    let mirrorRanges = Locked<[MailboxRange]>(MailboxRange.allCases)
    let providesPreviews = Locked(false)
    let bodyHTML = Locked<String?>(nil)
    let startValue = Locked<String?>(nil)
    let searchTotals = Locked(true)
    let everywhereFolder = Locked<String?>(nil)
    let folderList = Locked<[Folder]?>(nil)
    let failingFolders = Locked<Set<String>>([])
    let failAfterChunks = Locked<Int?>(nil)
    let chunks = Locked<[Int]>([])
    let listings = Locked<[(since: Date?, limit: Int?)]>([])
    let serverFlags = Locked<[String: Set<Flag>]>([:])
    let cursors = Locked<[String?]>([])
    let knowns = Locked<[[String]]>([])
    let holds = Locked<Set<String>>([])
    let validity = Locked<String?>(nil)
    let failListing = Locked(false)
    let waiting = Locked<[(name: String, continuation: CheckedContinuation<Void, Never>)]>([])
    let saves = Locked(0)
    let lastFolderID = Locked<String?>(nil)
    let separateDraftIDs = Locked(false)
    let mirrorsDrafts = Locked(false)
    let draftIDs = Locked<[String: String]>([:])
    let sendDraftFailure = Locked<(any Error)?>(nil)
    let fileSentFailure = Locked<(any Error)?>(nil)
    let senderList = Locked<[Participant]>([])
    let prefix: String

    init(prefix: String = "1") {
        self.prefix = prefix
    }

    private func note(_ name: String) throws {
        calls.with { $0.append(name) }
        if let error = failure.with({ $0 }) { throw error }
    }

    func listFolders() async throws -> [Folder] {
        try note("listFolders")
        return folderList.with { $0 } ?? [Folder(id: "INBOX", name: "INBOX", role: .inbox),
                                          Folder(id: "Archive", name: "Archive", role: .archive),
                                          Folder(id: "Trash", name: "Trash", role: .trash)]
    }

    func listMessages(folderID: String, query: String?, pageToken: String?, maxResults: Int) async throws -> MessagePage {
        try note("listMessages")
        if failingFolders.with({ $0.contains(folderID) }) { throw MailFailure.timeout }
        let all = stored(folderID)
        let found = query.map { needle in all.filter { $0.subject.localizedCaseInsensitiveContains(needle) } } ?? all
        let start = pageToken.flatMap(Int.init) ?? 0
        let end = min(found.count, start + maxResults)
        return MessagePage(messages: Array(found[start..<end]), nextPageToken: end < found.count ? String(end) : nil,
                           total: searchTotals.with { $0 } ? found.count : nil)
    }

    func stored(_ folderID: String) -> [MessageSummary] {
        corpus.with { $0[folderID] } ?? [MessageSummary(
            id: prefix + ":1:" + folderID, threadID: "t", subject: "Hello", from: "Anna", fromRaw: "Anna <anna@example.com>",
            toRaw: "me@example.com", snippet: "snippet", flags: [], folderIDs: [folderID], messageIDHeader: "<h1@x>")]
    }

    func fetchBody(messageID: String) async throws -> MessageBody {
        try note("fetchBody")
        return MessageBody(text: "plain text", html: bodyHTML.with { $0 })
    }

    func send(_ draft: Draft) async throws {
        await hold("send")
        try note("send")
    }
    func setFlags(messageID: String, add: Set<Flag>, remove: Set<Flag>) async throws { try note("setFlags") }
    func archive(messageID: String, folderID: String?) async throws {
        lastFolderID.with { $0 = folderID }
        try note("archive")
    }
    func move(messageID: String, toFolderID: String) async throws { try note("move") }
    func trash(messageID: String, folderID: String?) async throws { try note("trash") }
    func markSpam(messageID: String, folderID: String?) async throws { try note("markSpam") }
    func fetchAttachment(messageID: String, attachmentID: String) async throws -> Data { try note("attachment"); return Data([1]) }
    func fetchThread(messageID: String, threadID: String) async throws -> [MessageSummary] { try note("thread"); return [] }

    func saveDraft(_ draft: Draft, replacing draftID: String?, into folderID: String?) async throws -> SavedDraft {
        await hold("saveDraft")
        try note("saveDraft")
        let number = saves.with { count -> Int in
            count += 1
            return count
        }
        let mirrorID = prefix + ":\(8 + number):Drafts"
        let id = separateDraftIDs.with { $0 } ? (draftID ?? "draft:\(prefix):\(number)") : mirrorID
        drafts.with { $0[id] = draft }
        if mirrorsDrafts.with({ $0 }) {
            let replaced = draftID.map(mirrorID(ofDraft:))
            draftIDs.with { map in
                if let replaced { map[replaced] = nil }
                map[mirrorID] = id
            }
            corpus.with { corpus in
                var listed = (corpus["Drafts"] ?? []).filter { $0.id != replaced }
                listed.append(MessageSummary(id: mirrorID, threadID: "t", subject: draft.subject, from: "Me", fromRaw: "me@example.com",
                                             toRaw: draft.to ?? "", snippet: "s", receivedAt: Date(timeIntervalSince1970: 1_800_000_000),
                                             flags: [.seen, .draft], folderIDs: ["Drafts"],
                                             messageIDHeader: "<\(mirrorID)@x>"))
                corpus["Drafts"] = listed
            }
        }
        return SavedDraft(id: id, mirrorID: mirrorID)
    }

    func fetchDraft(messageID: String) async throws -> StoredDraft {
        try note("fetchDraft")
        let id = draftIDs.with { $0[messageID] } ?? (separateDraftIDs.with { $0 } ? "draft:" + messageID : messageID)
        return StoredDraft(id: id, draft: drafts.with { $0[id] } ?? Draft(subject: "", body: ""))
    }

    func deleteDraft(id: String) async throws {
        await hold("deleteDraft")
        try note("deleteDraft")
        removeServerDraft(id)
    }

    func sendDraft(id: String) async throws -> String? {
        await hold("sendDraft")
        try note("sendDraft")
        if let error = sendDraftFailure.with({ $0 }) { throw error }
        removeServerDraft(id)
        return nil
    }

    private func mirrorID(ofDraft id: String) -> String {
        draftIDs.with { $0.first { $0.value == id }?.key } ?? (id.hasPrefix("draft:") ? String(id.dropFirst("draft:".count)) : id)
    }

    private func removeServerDraft(_ id: String) {
        guard mirrorsDrafts.with({ $0 }) else { return }
        let gone = mirrorID(ofDraft: id)
        draftIDs.with { $0[gone] = nil }
        corpus.with { $0["Drafts"]?.removeAll { $0.id == gone } }
    }
    func wasSent(messageID: String, in folderID: String?) async throws -> Bool {
        await hold("wasSent")
        try note("wasSent")
        if let error = wasSentFailure.with({ $0 }) { throw error }
        return wasSentAnswer.with { $0 }
    }

    var filesSentCopy: Bool { true }

    func fileSent(_ draft: Draft, into folderID: String?) async throws {
        try note("fileSent")
        if let error = fileSentFailure.with({ $0 }) { throw error }
        filed.with { $0.append(folderID) }
    }
    var ranges: [MailboxRange] { mirrorRanges.with { $0 } }
    var fillsPreviews: Bool { providesPreviews.with { $0 } }

    func offersEverywhere(in folders: [Folder]) -> Bool {
        everywhereFolder.with { wanted in wanted.map { id in folders.contains { $0.id == id } } ?? false }
    }

    func unseen(folderID: String) async throws -> FolderCount? {
        try note("unseen")
        return counts.with { $0[folderID] }
    }

    func startCursor() async throws -> String? {
        try note("startCursor")
        return startValue.with { $0 }
    }

    func searchEverywhere(query: String, pageToken: String?, maxResults: Int) async throws -> MessagePage {
        try note("searchEverywhere:" + query + ":" + (pageToken ?? ""))
        let all = corpus.with { $0.filter { $0.key != "Trash" && $0.key != "Spam" }.values.flatMap { $0 } }
        let found = MirrorEngine.sorted(all.filter { $0.subject.localizedCaseInsensitiveContains(query) })
        let start = pageToken.flatMap(Int.init) ?? 0
        let end = min(found.count, start + maxResults)
        return MessagePage(messages: Array(found[start..<end]), nextPageToken: end < found.count ? String(end) : nil,
                           total: found.count)
    }

    private func hold(_ name: String) async {
        guard holds.with({ $0.contains(name) }) else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            waiting.with { $0.append((name, continuation)) }
        }
    }

    func release() {
        holds.with { $0 = [] }
        let pending = waiting.with { queue in
            defer { queue = [] }
            return queue
        }
        pending.forEach { $0.continuation.resume() }
    }

    func release(only name: String) {
        holds.with { $0 = $0.subtracting([name]) }
        let pending = waiting.with { queue -> [CheckedContinuation<Void, Never>] in
            let mine = queue.filter { $0.name == name }.map(\.continuation)
            queue.removeAll { $0.name == name }
            return mine
        }
        pending.forEach { $0.resume() }
    }

    func listIDs(folderID: String, since: Date?, limit: Int?) async throws -> MirrorListing {
        try note("listIDs")
        if failListing.with({ $0 }) { throw MailFailure.timeout }
        listings.with { $0.append((since, limit)) }
        await hold("listIDs")
        let all = stored(folderID)
        let inside = all.filter { message in since.map { (message.receivedAt ?? .distantFuture) >= $0 } ?? true }
        let wanted = limit.map { Array(inside.prefix($0)) } ?? inside
        return MirrorListing(ids: wanted.map(\.id), hasOlder: wanted.count < all.count, validity: validity.with { $0 })
    }

    func fetchSummaries(folderID: String, ids: [String]) async throws -> [MessageSummary] {
        try note("fetchSummaries")
        await hold("fetchSummaries")
        let done = chunks.with { list -> Int in
            list.append(ids.count)
            return list.count
        }
        if let limit = failAfterChunks.with({ $0 }), done > limit { throw MailFailure.timeout }
        let all = stored(folderID)
        let wanted = Set(ids)
        return all.filter { wanted.contains($0.id) }
    }

    func refreshFlags(folderID: String, known: [String], cursor: String?) async throws -> FlagRefresh {
        try note("refreshFlags")
        await hold("refreshFlags")
        cursors.with { $0.append(cursor) }
        knowns.with { $0.append(known) }
        let overrides = serverFlags.with { $0 }
        return FlagRefresh(flags: overrides.filter { known.contains($0.key) }, cursor: "c\(cursors.with { $0.count })")
    }

    func senders() async throws -> [Participant] { senderList.with { $0 } }

    func supportsPurge() async throws -> Bool { true }
    func purge(messageID: String) async throws { try note("purge") }
}

@MainActor
private final class FakeAccess: AccessPort {
    var transport: (any MailTransportPort)?
    var transports: [Connector.ID: any MailTransportPort] = [:]
    var connected = true
    var connectorList = [Connector(id: "a", provider: "imap", capabilities: [.mail], owner: .company, title: "A",
                         account: "me@example.com", state: .connected(probed: Date()))]
    private var stocks: [String: Any] = [:]
    private var listeners: [AsyncStream<ConnectorEvent>.Continuation] = []
    let reported = Locked<[RunProgress]>([])
    let tracks = Locked<[Capability]>([])
    let open = Locked<Int>(0)

    func track<T>(_ connector: Connector.ID, _ capability: Capability, body: @MainActor (SyncReporter) async -> T) async -> T {
        tracks.with { $0.append(capability) }
        open.with { $0 += 1 }
        defer { open.with { $0 -= 1 } }
        let sink = reported
        return await body(SyncReporter { progress in sink.with { $0.append(progress) } })
    }

    func records<T: SyncRecord>(_ kind: DataKind, as type: T.Type) -> RecordFeedState<T> {
        let key = kind.rawValue
        if let existing = stocks[key] as? RecordFeedState<T> { return existing }
        let made = RecordFeedState<T>(refresher: {})
        stocks[key] = made
        return made
    }

    func port<P>(_ port: P.Type, for connector: Connector.ID) throws(HubFailure) -> P {
        guard connected, let typed = (transports[connector] ?? transport) as? P else { throw .notConnected(connector) }
        return typed
    }

    func connectors(for capability: Capability) -> [Connector] { connectorList.filter { $0.capabilities.contains(capability) } }
    func configured(for capability: Capability) -> [Connector] { connectors(for: capability) }
    func classify(_ error: any Error, connector: Connector.ID) -> Classification { MailFailureEngine.classify(error) }

    var events: AsyncStream<ConnectorEvent> {
        let (stream, continuation) = AsyncStream<ConnectorEvent>.makeStream()
        listeners.append(continuation)
        return stream
    }

    func emit(_ event: ConnectorEvent) { listeners.forEach { $0.yield(event) } }
}

@MainActor
private struct Rig {
    let access = FakeAccess()
    let transport = TransportDouble()
    let database: SQLiteStore
    let events = Broadcast<MailboxEvent>()
    let outbox: OutboxStore
    let mailbox: MailboxStore
    let chosen: Locked<MailboxRange>

    init(range: MailboxRange = .standard, now: @escaping @Sendable () -> Date = { Date() }) throws {
        let chosen = Locked(range)
        self.chosen = chosen
        database = try SQLiteStore(path: ":memory:")
        access.transport = transport
        outbox = OutboxStore(access: access, database: database, events: events)
        mailbox = MailboxStore(access: access, database: database, outbox: outbox, events: events, now: now,
                               range: { _ in chosen.with { $0 } })
    }

    func fill(_ folder: String, count: Int, from start: Date, step: TimeInterval = -3_600, subject: String = "Note",
              flags: Set<Flag> = [.seen]) {
        let messages = (0..<count).map { index in
            MessageSummary(id: "1:\(index):" + folder, threadID: "t\(index)", subject: subject + " \(index)", from: "Anna",
                           fromRaw: "Anna <anna@example.com>", toRaw: "me@example.com", snippet: "s",
                           receivedAt: start.addingTimeInterval(Double(index) * step), flags: flags, folderIDs: [folder],
                           messageIDHeader: "<m\(index)@x>")
        }
        transport.corpus.with { $0[folder] = messages }
    }

    func addMailbox(_ id: Connector.ID, prefix: String) -> TransportDouble {
        let other = TransportDouble(prefix: prefix)
        access.transports[id] = other
        access.connectorList.append(Connector(id: id, provider: "imap", capabilities: [.mail], owner: .company, title: id.uppercased(),
                                    account: id + "@example.com", state: .connected(probed: Date())))
        return other
    }
}

final class MailTests: XCTestCase {
    private func parse(_ text: String) throws -> IMAPResponse {
        try IMAPResponseParser.parse(Data(text.utf8))
    }

    private func fetched(_ text: String) throws -> IMAPFetched {
        guard case .data(let values) = try parse(text), let fetched = try IMAPFetched.parse(values) else {
            throw MailFailure.malformedResponse(text)
        }
        return fetched
    }

    func testDraftKeepsHTMLAndMessageIDThroughEncoding() throws {
        let draft = Draft(to: "a@b.de", subject: "S", body: "plain",
                          attachments: [Attachment(filename: "f.txt", mimeType: "text/plain", data: Data([1, 2]))],
                          bodyHTML: "<p>html</p>", messageID: "abc")
        let decoded = try JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(draft))
        XCTAssertEqual(decoded, draft)
        XCTAssertEqual(decoded.bodyHTML, "<p>html</p>")
        XCTAssertEqual(decoded.messageID, "abc")
        let old = Data(#"{"subject":"S","body":"b"}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(Draft.self, from: old).attachments, [])
    }

    func testFromHeaderCarriesTheEncodedNameInBothBuilders() throws {
        let account = Account(id: "a", displayName: "Konto", address: "me@example.com",
                              incoming: ServerSettings(host: "", port: 0, security: .ssl, username: ""), outgoing: ServerSettings(host: "", port: 0, security: .ssl, username: ""))
        let draft = Draft(to: "x@example.com", subject: "S", body: "b",
                          from: Participant(name: "J\u{F6}rg M\u{FC}ller", address: "alias@example.com"))
        let built = try MessageEngine.build(draft, account: account)
        let text = String(decoding: built.data, as: UTF8.self)
        XCTAssertEqual(built.sender, "alias@example.com")
        let line = try XCTUnwrap(text.components(separatedBy: "\r\n").first { $0.hasPrefix("From:") })
        XCTAssertTrue(line.hasPrefix("From: =?UTF-8?B?"))
        XCTAssertTrue(line.hasSuffix("<alias@example.com>"))
        let raw = String(decoding: MessageEngine.buildRaw(draft, domain: "d"), as: UTF8.self)
        XCTAssertTrue(raw.hasPrefix("From: =?UTF-8?B?"))
        XCTAssertEqual(MessageEngine.sender(line.replacingOccurrences(of: "From: ", with: ""))?.name, "J\u{F6}rg M\u{FC}ller")
        let plain = try MessageEngine.build(Draft(to: "x@example.com", subject: "S", body: "b"), account: account)
        XCTAssertTrue(String(decoding: plain.data, as: UTF8.self).contains("From: Konto <me@example.com>"))
    }

    func testSendersPutTheAccountFirstAndTheChosenNameOverridesAll() {
        let stored = [Participant(name: "Alias", address: "shop@example.com"), Participant(name: "Ich", address: "ME@example.com")]
        let plain = SenderEngine.merged(account: "me@example.com", chosen: "", profile: "Profil", stored: stored)
        XCTAssertEqual(plain.map(\.address), ["me@example.com", "shop@example.com"])
        XCTAssertEqual(plain.map(\.name), ["Ich", "Alias"])
        let named = SenderEngine.merged(account: "me@example.com", chosen: " Neu ", profile: "Profil", stored: stored)
        XCTAssertEqual(named.map(\.name), ["Neu", "Neu"])
        let bare = SenderEngine.merged(account: "me@example.com", chosen: "", profile: "Profil", stored: [])
        XCTAssertEqual(bare, [Participant(id: 0, name: "Profil", address: "me@example.com")])
        XCTAssertEqual(SenderEngine.receiving(plain, headers: ["x@y.de", "Shop <SHOP@example.com>"])?.address, "shop@example.com")
        XCTAssertNil(SenderEngine.receiving(plain, headers: ["x@y.de"]))
    }

    @MainActor
    func testRepliesAndForwardsComeFromTheAddressTheMailWasSentTo() async throws {
        let rig = try Rig()
        rig.transport.senderList.with { $0 = [Participant(name: "Me", address: "me@example.com"), Participant(name: "Shop", address: "shop@example.com")] }
        rig.transport.corpus.with {
            $0["INBOX"] = [MessageSummary(id: "1:1:INBOX", threadID: "t", subject: "Hi", from: "Anna", fromRaw: "Anna <anna@example.com>",
                                          toRaw: "Team <shop@example.com>, bob@example.com", snippet: "s", flags: [], folderIDs: ["INBOX"],
                                          messageIDHeader: "<h1@x>")]
        }
        _ = await rig.mailbox.senders("a")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        let repliedID = await state.reply(to: "1:1:INBOX", all: true)
        let replied = try XCTUnwrap(repliedID)
        XCTAssertEqual(state.draft(replied)?.draft.from?.address, "shop@example.com")
        XCTAssertEqual(state.draft(replied)?.draft.from?.name, "Shop")
        XCTAssertEqual(state.draft(replied)?.draft.cc, "bob@example.com")
        let forwardedID = await state.forward("1:1:INBOX")
        let forwarded = try XCTUnwrap(forwardedID)
        XCTAssertEqual(state.draft(forwarded)?.draft.from?.address, "shop@example.com")
        let fresh = try XCTUnwrap(state.compose())
        XCTAssertEqual(state.draft(fresh)?.draft.from?.address, "me@example.com")
    }

    @MainActor
    func testRepliesGoToTheReplyToAddressAndASecondReplyReopensTheFirstDraft() async throws {
        let rig = try Rig()
        rig.transport.corpus.with {
            $0["INBOX"] = [MessageSummary(id: "1:1:INBOX", threadID: "t", subject: "Form", from: "Site", fromRaw: "Site <noreply@site.test>",
                                          toRaw: "me@example.com", replyToRaw: "Kim <kim@guest.test>", snippet: "s", flags: [],
                                          folderIDs: ["INBOX"], messageIDHeader: "<h1@x>")]
        }
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        let firstID = await state.reply(to: "1:1:INBOX")
        let first = try XCTUnwrap(firstID)
        XCTAssertEqual(state.draft(first)?.draft.to, "Kim <kim@guest.test>")
        let secondID = await state.reply(to: "1:1:INBOX")
        XCTAssertEqual(secondID, first)
        XCTAssertEqual(state.drafts.count, 1)
    }

    @MainActor
    func testChangingTheSenderAcrossMailboxesMovesTheDraftAndDeletesTheOldOne() async throws {
        let rig = try Rig()
        let other = rig.addMailbox("b", prefix: "2")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.addRecipient(id, .to, entry: "x@y.de")
        state.edit(id) {
            $0.subject = "S"
            $0.receiptTo = "me@example.com"
        }
        await state.save(id)
        XCTAssertNotNil(state.draft(id)?.remoteID)
        await state.setFrom(id, connector: "b")
        let moved = try XCTUnwrap(state.draft(id))
        XCTAssertEqual(moved.connector, "b")
        XCTAssertNil(moved.remoteID)
        XCTAssertNil(moved.mirrorID)
        XCTAssertEqual(moved.draft.from?.address, "b@example.com")
        XCTAssertEqual(moved.draft.receiptTo, "b@example.com")
        XCTAssertTrue(rig.transport.calls.with { $0.contains("deleteDraft") })
        XCTAssertFalse(other.calls.with { $0.contains("deleteDraft") })
        XCTAssertEqual(state.selectedConnector, "b")
        XCTAssertEqual(state.frontRef, .draft(id))
        await state.refreshSenders()
        XCTAssertEqual(state.senderChoices.map(\.connector), ["a", "b"])
        rig.access.connectorList[1].state = .failed(Hint(text: "x"))
        await state.refreshAccounts()
        XCTAssertEqual(state.senderChoices.map(\.connector), ["a"])
    }

    @MainActor
    func testEditsDuringASaveLeadToOneFollowUpSaveOfTheSameProviderDraft() async throws {
        let rig = try Rig()
        rig.transport.separateDraftIDs.with { $0 = true }
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .milliseconds(10), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "First" }
        rig.transport.holds.with { $0 = ["saveDraft"] }
        let first = Task { await state.save(id) }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        state.edit(id) { $0.subject = "Second" }
        XCTAssertEqual(state.draft(id)?.state, .saving)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(rig.transport.waiting.with { $0.count }, 1)
        rig.transport.release()
        await first.value
        guard case .saved = state.draft(id)?.state else { return XCTFail() }
        XCTAssertEqual(rig.transport.saves.with { $0 }, 2)
        XCTAssertEqual(rig.transport.drafts.with { Array($0.keys) }, [try XCTUnwrap(state.draft(id)?.remoteID)])
        XCTAssertEqual(rig.transport.drafts.with { $0.values.first?.subject }, "Second")
    }

    @MainActor
    func testChangingTheSenderDuringASaveKeepsTheOldMailboxDraftOffTheMovedCard() async throws {
        let rig = try Rig()
        _ = rig.addMailbox("b", prefix: "2")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "S" }
        rig.transport.holds.with { $0 = ["saveDraft"] }
        let saving = Task { await state.save(id) }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        let moving = Task { await state.setFrom(id, connector: "b") }
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(state.draft(id)?.connector, "a")
        rig.transport.release()
        await saving.value
        await moving.value
        let moved = try XCTUnwrap(state.draft(id))
        XCTAssertEqual(moved.connector, "b")
        XCTAssertNil(moved.remoteID)
        XCTAssertNil(moved.mirrorID)
        XCTAssertEqual(moved.state, .edited)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("deleteDraft") })
    }

    @MainActor
    private func failedSend() async throws -> (rig: Rig, state: InboxState, id: UUID, item: OutboxItem) {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.addRecipient(id, .to, entry: "x@y.de")
        state.edit(id) { $0.subject = "S" }
        rig.transport.failure.with { $0 = MailFailure.smtpRejected(550, "5.1.1 no such user") }
        await state.send(id)
        rig.transport.failure.with { $0 = nil }
        guard case .sendFailed = state.draft(id)?.state, let item = rig.outbox.outbox.first else {
            XCTFail()
            throw MailFailure.timeout
        }
        return (rig, state, id, item)
    }

    @MainActor
    func testAnOutboxMailThatIsBeingCheckedIsNeitherSavedAsADraftNorDiscarded() async throws {
        let (rig, state, id, item) = try await failedSend()
        rig.transport.holds.with { $0 = ["wasSent"] }
        let retry = Task { @MainActor in await rig.outbox.resend(item.id, item.draft, draftID: nil) }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        XCTAssertEqual(rig.outbox.outbox.first?.state, .checking)
        XCTAssertFalse(rig.outbox.discard(item.id))
        await state.save(id)
        XCTAssertEqual(rig.transport.saves.with { $0 }, 0)
        XCTAssertEqual(state.draft(id)?.state, .queuedInOutbox)
        XCTAssertEqual(state.draft(id)?.outboxID, item.id)
        await state.handle(.outboxChanged)
        await state.discardQueued(item.id.uuidString)
        XCTAssertEqual(state.draft(id)?.outboxID, item.id)
        XCTAssertEqual(rig.outbox.outbox.count, 1)
        rig.transport.release()
        _ = await retry.value
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("send") })
        XCTAssertEqual(rig.transport.saves.with { $0 }, 0)
    }

    @MainActor
    func testAnOutboxMailThatStartsSendingDuringASaveKeepsItsPlaceAndLeavesNoSecondCopy() async throws {
        let (rig, state, id, item) = try await failedSend()
        rig.transport.holds.with { $0 = ["saveDraft"] }
        let saving = Task { @MainActor in await state.save(id) }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        rig.transport.holds.with { $0 = ["saveDraft", "wasSent"] }
        let retry = Task { @MainActor in await rig.outbox.resend(item.id, item.draft, draftID: nil) }
        try await wait { rig.transport.waiting.with { $0.count } == 2 }
        rig.transport.release(only: "saveDraft")
        await saving.value
        XCTAssertEqual(state.draft(id)?.state, .queuedInOutbox)
        XCTAssertEqual(state.draft(id)?.outboxID, item.id)
        XCTAssertNil(state.draft(id)?.remoteID)
        XCTAssertEqual(rig.outbox.outbox.count, 1)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("deleteDraft") })
        rig.transport.release()
        _ = await retry.value
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
    }

    @MainActor
    func testAFailedMoveToAnotherSenderDropsTheQueuedSendInsteadOfSendingFromTheOldMailbox() async throws {
        let rig = try Rig()
        _ = rig.addMailbox("b", prefix: "2")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.addRecipient(id, .to, entry: "x@y.de")
        state.edit(id) { $0.subject = "S" }
        await state.save(id)
        XCTAssertNotNil(state.draft(id)?.remoteID)
        rig.transport.holds.with { $0 = ["deleteDraft"] }
        let moving = Task { await state.setFrom(id, connector: "b") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        await state.send(id)
        rig.transport.failure.with { $0 = MailFailure.timeout }
        rig.transport.release()
        await moving.value
        let kept = try XCTUnwrap(state.draft(id))
        XCTAssertEqual(kept.connector, "a")
        XCTAssertNotNil(kept.remoteID)
        XCTAssertNotNil(kept.saveFailure)
        XCTAssertFalse([DraftState.sending, .sent, .queuedInOutbox].contains(kept.state))
        XCTAssertFalse(rig.transport.calls.with { $0.contains("send") || $0.contains("sendDraft") })
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
    }

    @MainActor
    func testAPendingDraftDeleteThatFindsNothingIsDroppedButATimeoutIsKept() async throws {
        let rig = try Rig()
        rig.transport.failure.with { $0 = MailFailure.messageNotFound("x") }
        await rig.outbox.abandonDraft("a", draftID: "gone")
        await rig.outbox.retryPendingDeletes()
        rig.transport.failure.with { $0 = nil }
        rig.transport.calls.with { $0 = [] }
        await rig.outbox.retryPendingDeletes()
        XCTAssertFalse(rig.transport.calls.with { $0.contains("deleteDraft") })
        rig.transport.failure.with { $0 = MailFailure.timeout }
        await rig.outbox.abandonDraft("a", draftID: "later")
        await rig.outbox.retryPendingDeletes()
        rig.transport.failure.with { $0 = nil }
        rig.transport.calls.with { $0 = [] }
        await rig.outbox.retryPendingDeletes()
        XCTAssertTrue(rig.transport.calls.with { $0.contains("deleteDraft") })
    }

    func testSwappingTheSignatureKeepsTheRichTextAround() {
        var draft = Draft(subject: "", body: "Hi\n\nJonas", bodyHTML: "<div><b>Hi</b></div><div><br></div><div>Jonas</div>", signed: "Jonas")
        draft.resign(to: MailboxSignature(text: "Lea & Co"))
        XCTAssertEqual(draft.body, "Hi\n\nLea & Co")
        XCTAssertEqual(draft.bodyHTML, "<div><b>Hi</b></div><div><br></div><div>Lea &amp; Co</div>")
        draft.signatureOff = true
        draft.resign(to: nil)
        XCTAssertEqual(draft.body, "Hi")
        XCTAssertEqual(draft.bodyHTML, "<div><b>Hi</b></div>")
        draft.signatureOff = false
        draft.resign(to: MailboxSignature(text: "Lea"))
        XCTAssertEqual(draft.bodyHTML, "<div><b>Hi</b></div><div><br></div><div>Lea</div>")
    }

    func testSwapIsSkippedWhenTheSignatureWasEdited() {
        let html = "<div><b>Hi</b></div><div><b>Jonas</b></div>"
        var draft = Draft(subject: "", body: "Hi\nJonas", bodyHTML: html, signed: "Jonas")
        draft.resign(to: MailboxSignature(text: "Lea"))
        XCTAssertEqual(draft.body, "Hi\nJonas")
        XCTAssertEqual(draft.bodyHTML, html)
        XCTAssertEqual(draft.signed, "Jonas")
    }

    func testRawBuilderForGmailUsesTheSameBuilder() {
        let draft = Draft(to: "x@example.com", subject: "Gr\u{FC}\u{DF}e", body: "line", inReplyTo: "ref@x",
                          bodyHTML: "<b>x</b>", messageID: "m1")
        let text = String(decoding: MessageEngine.buildRaw(draft, domain: "mail.gmail.com"), as: UTF8.self)
        XCTAssertTrue(text.contains("Message-ID: <m1@mail.gmail.com>"))
        XCTAssertTrue(text.contains("In-Reply-To: <ref@x>"))
        XCTAssertTrue(text.contains("multipart/alternative; boundary=\"alt_m1\""))
        XCTAssertTrue(text.contains("Subject: =?UTF-8?B?"))
        XCTAssertFalse(text.contains("From:"))
    }

    func testRichTextBecomesHTMLOnlyWhenFormatted() {
        XCTAssertNil(RichTextEngine.html([RichParagraph(runs: [RichRun("plain")]), RichParagraph(runs: [])]))
        let html = RichTextEngine.html([
            RichParagraph(runs: [RichRun("a<b", bold: true), RichRun(" & "), RichRun("x", italic: true, underline: true)]),
            RichParagraph(runs: []),
            RichParagraph(list: .bullet, runs: [RichRun("one")]),
            RichParagraph(list: .bullet, runs: [RichRun("site", link: "https://x.de/?a=1&b=\"2\"")]),
            RichParagraph(list: .number, runs: [RichRun("first")]),
            RichParagraph(runs: [RichRun("end")]),
        ])
        XCTAssertEqual(html, "<div><b>a&lt;b</b> &amp; <i><u>x</u></i></div><div><br></div><ul><li>one</li>"
            + "<li><a href=\"https://x.de/?a=1&amp;b=&quot;2&quot;\">site</a></li></ul><ol><li>first</li></ol><div>end</div>")
        XCTAssertEqual(RichTextEngine.html([RichParagraph(list: .number, runs: [RichRun("x")])]), "<ol><li>x</li></ol>")
        XCTAssertEqual(RichTextEngine.marker(.bullet, position: 3), "\u{2022} ")
        XCTAssertEqual(RichTextEngine.marker(.number, position: 3), "3. ")
    }

    func testReadReceiptHeaderOnlyWhenAsked() throws {
        let account = Account(id: "a", displayName: "Me", address: "me@example.com", incoming: ServerSettings(host: "", port: 0, security: .ssl, username: ""), outgoing: ServerSettings(host: "", port: 0, security: .ssl, username: ""))
        let plain = Draft(to: "x@example.com", subject: "s", body: "b")
        var asked = plain
        asked.receiptTo = "me@example.com"
        let header = "Disposition-Notification-To: <me@example.com>"
        XCTAssertFalse(String(decoding: try MessageEngine.build(plain, account: account).data, as: UTF8.self).contains("Disposition"))
        XCTAssertTrue(String(decoding: try MessageEngine.build(asked, account: account).data, as: UTF8.self).contains(header))
        XCTAssertTrue(String(decoding: MessageEngine.buildRaw(asked, domain: "d"), as: UTF8.self).contains(header))
        XCTAssertFalse(String(decoding: MessageEngine.buildRaw(plain, domain: "d"), as: UTF8.self).contains("Disposition"))
        XCTAssertEqual(MessageEngine.receiptAddress(" <me@example.com> "), "me@example.com")
        XCTAssertNil(MessageEngine.receiptAddress("<>"))
        XCTAssertNil(MessageEngine.receiptAddress(nil))
        XCTAssertEqual(try JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(asked)).receiptTo, "me@example.com")
    }

    func testBuilderRejectsMissingRecipientsExceptForDrafts() throws {
        let account = Account(id: "a", displayName: "", address: "me@example.com", incoming: ServerSettings(host: "", port: 0, security: .ssl, username: ""), outgoing: ServerSettings(host: "", port: 0, security: .ssl, username: ""))
        XCTAssertThrowsError(try MessageEngine.build(Draft(subject: "s", body: "b"), account: account)) {
            XCTAssertEqual($0 as? MailFailure, .noRecipients)
        }
        XCTAssertNoThrow(try MessageEngine.build(Draft(subject: "s", body: "b"), account: account, asDraft: true))
    }

    func testAddressListSplitsOnCommaAndSemicolonRespectingQuotes() {
        let list = "\"Gray, Terry\" <gray@cac.washington.edu>, plain@example.com; Other <o@example.org>"
        XCTAssertEqual(AddressListParser.split(list).count, 3)
        XCTAssertEqual(AddressListParser.parseMailbox("\"Gray, Terry\" <gray@x.org>")?.name, "Gray, Terry")
        XCTAssertNil(AddressListParser.parseMailbox("not an address"))
        XCTAssertEqual(AddressEngine.email("A <Foo@Bar.de>"), "foo@bar.de")
        XCTAssertEqual(RecipientEngine.format(RecipientEngine.parse("A <a@x.de>, b@y.de")), "A <a@x.de>, b@y.de")
        XCTAssertEqual(RecipientEngine.entry(name: "Gray, Terry", address: "g@x.org"), "\"Gray, Terry\" <g@x.org>")
    }

    func testResponseParsing() throws {
        XCTAssertEqual(try parse("a001 OK LOGIN completed"), .tagged(tag: "a001", status: .ok, code: nil, text: "LOGIN completed"))
        XCTAssertEqual(try parse("a002 NO [AUTHENTICATIONFAILED] Invalid credentials"),
                       .tagged(tag: "a002", status: .no, code: IMAPResponseCode(name: "AUTHENTICATIONFAILED", values: []),
                               text: "Invalid credentials"))
        XCTAssertEqual(try parse("+ Ready"), .continuation("Ready"))
        XCTAssertEqual(try parse("* SEARCH 2 84"), .data([.atom("SEARCH"), .number(2), .number(84)]))
        XCTAssertEqual(IMAPResponseParser.literalSize(endingLine: Data("* 1 FETCH (BODY[TEXT] {342}".utf8)), 342)
        XCTAssertNil(IMAPResponseParser.literalSize(endingLine: Data("* 1 EXISTS".utf8)))
        let literal = try fetched("* 1 FETCH (BODY[TEXT] {11}\r\nHello World UID 4)")
        XCTAssertEqual(literal.sections["TEXT"], Data("Hello World".utf8))
        XCTAssertEqual(literal.uid, 4)
        XCTAssertEqual(try fetched("* 1 FETCH (BODY[TEXT] {9}\r\nHello Wor UID 5)").sections["TEXT"], Data("Hello Wor".utf8))
    }

    func testEnvelopeAndBodyStructure() throws {
        let raw = "* 12 FETCH (FLAGS (\\Seen) INTERNALDATE \"17-Jul-1996 02:44:25 -0700\" RFC822.SIZE 4286 ENVELOPE (\"Wed, 17 Jul 1996 02:23:25 -0700 (PDT)\" \"IMAP4rev1 WG mtg\" ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((NIL NIL \"imap\" \"cac.washington.edu\")) ((NIL NIL \"minutes\" \"CNRI.Reston.VA.US\") (\"John Klensin\" NIL \"KLENSIN\" \"MIT.EDU\")) NIL NIL \"<B27397@cac.washington.edu>\"))"
        let result = try fetched(raw)
        XCTAssertEqual(result.flags, ["\\seen"])
        XCTAssertEqual(result.envelope?.from.first?.display, "Terry Gray")
        XCTAssertEqual(result.envelope?.cc.count, 2)
        XCTAssertEqual(result.internalDate, Date(timeIntervalSince1970: 837_596_665))
        XCTAssertEqual(result.envelope?.date.flatMap(DateEngine.parseMessageDate), Date(timeIntervalSince1970: 837_595_405))
        let nested = "* 3 FETCH (BODYSTRUCTURE ((\"TEXT\" \"HTML\" (\"CHARSET\" \"utf-8\") NIL NIL \"QUOTED-PRINTABLE\" 20 1 NIL NIL NIL)(\"APPLICATION\" \"PDF\" (\"NAME\" \"a.pdf\") NIL NIL \"BASE64\" 100 NIL (\"ATTACHMENT\" (\"FILENAME\" \"a.pdf\")) NIL) \"MIXED\" (\"BOUNDARY\" \"x\") NIL NIL))"
        let structure = try XCTUnwrap(try fetched(nested).structure)
        XCTAssertEqual(structure.firstHTML?.section, "1")
        XCTAssertNil(structure.firstPlainText)
        XCTAssertEqual(structure.attachments.first?.filename, "a.pdf")
        let single = try XCTUnwrap(try fetched("* 1 FETCH (BODYSTRUCTURE (\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 3028 92))").structure)
        XCTAssertEqual(single.section, "1")
        XCTAssertEqual(single.firstPlainText?.section, "1")
    }

    func testFolderNamesAndEncodedWords() {
        XCTAssertEqual(IMAPFolderNameCodec.decode("~peter/mail/&U,BTFw-/&ZeVnLIqe-"), "~peter/mail/\u{53F0}\u{5317}/\u{65E5}\u{672C}\u{8A9E}")
        XCTAssertEqual(IMAPFolderNameCodec.encode("Entw\u{FC}rfe & mehr"), "Entw&APw-rfe &- mehr")
        XCTAssertEqual(IMAPFolderNameCodec.encode("~ peter"), "~ peter")
        XCTAssertEqual(MIME.decodeEncodedWords("=?ISO-8859-1?Q?a?= b"), "a b")
        XCTAssertEqual(MIME.decodeEncodedWords("=?UTF-8?Q?Keld_J=C3=B8rn_Simonsen?= <keld@dkuug.dk>"), "Keld J\u{F8}rn Simonsen <keld@dkuug.dk>")
        XCTAssertEqual(String(decoding: MIME.decodeQuotedPrintable(Data("Caf=C3=A9 =\r\nzu".utf8)), as: UTF8.self), "Caf\u{E9} zu")
        XCTAssertEqual(MIME.resolveExtended([("filename*", "UTF-8''%E2%82%AC%20rates.txt")])["filename"], "\u{20AC} rates.txt")
        XCTAssertEqual(MIME.resolveExtended([("filename*0*", "utf-8''long%20"), ("filename*1*", "name.txt")])["filename"], "long name.txt")
        XCTAssertEqual(MIME.parseHeaders(Data("Subject: one\r\n two\r\nFrom: a@b.c\r\n\r\nbody".utf8)).first?.value, "one two")
    }

    func testSMTPPieces() async throws {
        XCTAssertEqual(SMTPDotStuffing.apply(Data("Hi\r\n.hidden\r\n..two\r\n.".utf8)), Data("Hi\r\n..hidden\r\n...two\r\n..\r\n.\r\n".utf8))
        let reply = try SMTPReply.assemble(["250-smtp.example.com greets", "250-SIZE 14680064", "250 STARTTLS"])
        XCTAssertEqual(reply.code, 250)
        XCTAssertEqual(reply.lines.count, 3)
        XCTAssertThrowsError(try SMTPReply.parseLine("xx"))
        let stream = ScriptedStream(greeting: ["220 hi"]) { line in
            if line.hasPrefix("EHLO") { return ["250-h", "250 AUTH PLAIN"] }
            if line.hasPrefix("AUTH") { return ["235 ok"] }
            if line.hasPrefix("MAIL") || line.hasPrefix("RCPT") { return ["250 ok"] }
            if line == "DATA" { return ["354 go"] }
            if line == "." { return ["250 queued"] }
            if line == "QUIT" { return ["221 bye"] }
            return []
        }
        let settings = ServerSettings(host: "h", port: 465, security: .ssl, username: "u")
        let session = try await SMTPSession.open(settings: settings, opener: { _, _, _ in stream })
        try await session.authenticate(user: "u", credential: .password("s"))
        try await session.send(from: "a@b.c", recipients: ["d@e.f"], message: Data("Hi\r\n.x\r\n".utf8))
        let wire = stream.sent.with { $0.map { String(decoding: $0, as: UTF8.self) }.joined() }
        XCTAssertTrue(wire.contains("..x"))
    }

    func testFailureClassification() {
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.authenticationRejected("NO [AUTHENTICATIONFAILED] bad")).kind, .signIn)
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.timeout).kind, .transient)
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.smtpRejected(451, "4.3.0 try later")).kind, .transient)
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.smtpRejected(535, "5.7.8 bad")).kind, .signIn)
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.recipientRejected("x@y", 550, "5.1.1 no")).original.extra["recipient"], "x@y")
        XCTAssertEqual(MailFailureEngine.classify(MailFailure.messageNotFound("1")).kind, .rejected)
    }

    func testConnectionValuesAreValidated() throws {
        let base = ["address": "jo@example.test", "password": "pw", "incomingHost": "imap.example.test", "outgoingHost": "smtp.example.test"]
        let connection = try ConnectionSettings(values: base)
        XCTAssertEqual(connection.incoming.port, 993)
        XCTAssertEqual(connection.outgoing.port, 465)
        XCTAssertEqual(connection.username, "jo@example.test")
        XCTAssertThrowsError(try ConnectionSettings(values: base.merging(["incomingSecurity": "none"]) { $1 })) {
            XCTAssertEqual($0 as? ConnectionFailure, .insecure(field: "incomingSecurity"))
        }
        XCTAssertThrowsError(try ConnectionSettings(values: base.merging(["outgoingPort": "70000"]) { $1 }))
        XCTAssertThrowsError(try ConnectionSettings(values: base.merging(["address": "nope"]) { $1 }))
        XCTAssertEqual(try ConnectionSettings(values: connection.values), connection)
    }

    private func scriptedServer(capabilities: String = "", _ answer: @escaping @Sendable (String, String) -> [String]?) -> ScriptedStream {
        let last = Locked("")
        return ScriptedStream(greeting: ["* OK ready"]) { line in
            let tag = line.split(separator: " ").first.map(String.init) ?? ""
            if !line.contains(" ") { return [last.with { $0 } + " OK done"] }
            last.with { $0 = tag }
            if line.contains("AUTHENTICATE") { return ["+ "] }
            if line.hasSuffix("CAPABILITY") { return ["* CAPABILITY IMAP4rev1 AUTH=PLAIN UIDPLUS" + capabilities, "\(tag) OK done"] }
            return answer(tag, line) ?? ["\(tag) OK done"]
        }
    }

    func testIMAPSessionAsksForCapabilitiesAndAnswersTheContinuation() async throws {
        let stream = scriptedServer { _, _ in nil }
        let settings = ServerSettings(host: "h", port: 993, security: .ssl, username: "u")
        let session = try await IMAPClient.open(settings: settings, opener: { _, _, _ in stream })
        let plain = await session.has("AUTH=PLAIN")
        XCTAssertTrue(plain)
        try await session.authenticate(user: "u", credential: .password("s"))
        let uidplus = await session.has("UIDPLUS")
        XCTAssertTrue(uidplus)
        let wire = stream.sent.with { $0.map { String(decoding: $0, as: UTF8.self) }.joined() }
        XCTAssertTrue(wire.contains(Data("\0u\0s".utf8).base64EncodedString()))
    }

    func testWasSentSearchesTheFolderItIsGiven() async throws {
        let selected = Locked("")
        let stream = scriptedServer { tag, line in
            if line.contains("EXAMINE") {
                selected.with { $0 = line }
                return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"]
            }
            if line.contains("SEARCH") {
                return [selected.with { $0.hasSuffix("\"Sent\"") } ? "* SEARCH 5" : "* SEARCH", "\(tag) OK done"]
            }
            return nil
        }
        let settings = ServerSettings(host: "h", port: 993, security: .ssl, username: "u")
        let account = Account(id: "a", displayName: "Me", address: "me@example.com", incoming: settings, outgoing: settings)
        let client = IMAPSMTPClient(account: account, password: { "s" }, opener: { _, _, _ in stream })
        let sent = try await client.wasSent(messageID: "<m@x>", in: "Sent")
        XCTAssertTrue(sent)
        do {
            _ = try await client.wasSent(messageID: "<m@x>", in: nil)
            XCTFail("expected folderNotFound")
        } catch MailFailure.folderNotFound {
        }
    }

    func testListAsksForSpecialUseOnlyWhenTheServerAdvertisesIt() async throws {
        let seen = Locked<[String]>([])
        let stream = scriptedServer(capabilities: " SPECIAL-USE") { tag, line in
            if line.contains("LIST") {
                seen.with { $0.append(line) }
                return ["* LIST (\\HasNoChildren \\Junk) \"/\" \"Spamverdacht\"", "\(tag) OK done"]
            }
            return nil
        }
        let settings = ServerSettings(host: "h", port: 993, security: .ssl, username: "u")
        let account = Account(id: "a", displayName: "Me", address: "me@example.com", incoming: settings, outgoing: settings)
        let client = IMAPSMTPClient(account: account, password: { "s" }, opener: { _, _, _ in stream })
        let folders = try await client.listFolders()
        XCTAssertEqual(folders.map(\.role), [.spam])
        XCTAssertTrue(seen.with { $0 }.allSatisfy { $0.contains("RETURN (SPECIAL-USE)") })
    }

    private func listed(_ rows: [(String, String)]) -> [IMAPListEntry] {
        rows.map { attributes, path in
            IMAPListEntry(attributes: Set(attributes.split(separator: " ").map { $0.lowercased() }), delimiter: "/", path: path)
        }
    }

    func testRolesFollowAttributeThenProviderNames() {
        let gmx = listed([("", "INBOX"), ("", "Gesendet"), ("", "Entw\u{FC}rfe"), ("", "Spamverdacht"), ("", "Papierkorb"),
                          ("", "OUTBOX"), ("", "Kunden")])
        XCTAssertEqual(IMAPListEntry.roles(gmx), [.inbox, .sent, .drafts, .spam, .trash, .other, .other])
        let outlook = listed([("", "Junk Email"), ("", "Deleted Items"), ("", "Sent Items"), ("", "Archive")])
        XCTAssertEqual(IMAPListEntry.roles(outlook), [.spam, .trash, .sent, .archive])
        let ionos = listed([("", "Gesendete Objekte")])
        XCTAssertEqual(IMAPListEntry.roles(ionos), [.sent])
        let icloud = listed([("", "Deleted Messages"), ("", "Sent Messages")])
        XCTAssertEqual(IMAPListEntry.roles(icloud), [.trash, .sent])
    }

    @MainActor
    func testFoldersThatVanishLeaveNoRowsBehind() async throws {
        let rig = try Rig()
        rig.transport.folderList.with {
            $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Old", name: "Old", role: .other)]
        }
        rig.fill("Old", count: 2, from: Date())
        try await rig.mailbox.refreshFolders("a")
        try await rig.mailbox.refresh("a", folder: "Old")
        XCTAssertEqual(rig.mailbox.messages("a", folder: "Old").count, 2)
        rig.transport.folderList.with { $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox)] }
        try await rig.mailbox.refreshFolders("a")
        XCTAssertEqual(rig.mailbox.messages("a", folder: "Old").count, 0)
        XCTAssertNil(rig.mailbox.lastSync("a", folder: "Old"))
        XCTAssertNil(rig.mailbox.cursor("a", MailboxStore.reachKey("Old")))
    }

    private func oauthIMAP(capabilities: String, continuation: Bool = false, fail: Bool = false) -> ScriptedStream {
        let last = Locked("")
        let payload = XOAuth2Engine.initialResponse(user: "u@x", token: "tok")
        return ScriptedStream(greeting: ["* OK ready"]) { line in
            let tag = line.split(separator: " ").first.map(String.init) ?? ""
            if line == payload {
                let tagged = last.with { $0 }
                return fail ? ["+ eyJzdGF0dXMiOiI0MDEifQ==", "\(tagged) NO AUTHENTICATE failed"] : ["\(tagged) OK done"]
            }
            last.with { $0 = tag }
            if line.hasSuffix("CAPABILITY") { return ["* CAPABILITY IMAP4rev1 " + capabilities, "\(tag) OK done"] }
            if line.contains("AUTHENTICATE XOAUTH2 ") { return fail ? ["+ err", "\(tag) NO AUTHENTICATE failed"] : ["\(tag) OK done"] }
            if line.contains("AUTHENTICATE XOAUTH2") { return ["+ "] }
            return ["\(tag) OK done"]
        }
    }

    private func wire(_ stream: ScriptedStream) -> String {
        stream.sent.with { $0.map { String(decoding: $0, as: UTF8.self) }.joined() }
    }

    func testConnectionCheckAuthenticatesBothServersWithTheToken() async throws {
        let incoming = oauthIMAP(capabilities: "AUTH=XOAUTH2 SASL-IR")
        let outgoing = ScriptedStream(greeting: ["220 hi"]) { line in
            if line.hasPrefix("EHLO") { return ["250-h", "250-STARTTLS", "250 AUTH XOAUTH2"] }
            if line == "STARTTLS" { return ["220 go"] }
            if line.hasPrefix("AUTH XOAUTH2 ") { return ["235 ok"] }
            if line == "QUIT" { return ["221 bye"] }
            return []
        }
        let endpoints = OAuthMailEndpoints(incomingHost: "imap.test", incomingPort: 993, outgoingHost: "smtp.test", outgoingPort: 587)
        try await ConnectionCheck.probe(
            account: endpoints.account(id: "a", address: "u@x", name: "U"), credential: .accessToken("tok"),
            opener: { host, _, _ in host == "imap.test" ? incoming : outgoing })
        XCTAssertTrue(wire(incoming).contains("AUTHENTICATE XOAUTH2"))
        XCTAssertTrue(wire(outgoing).contains("AUTH XOAUTH2"))
    }

    func testSizeRejectionsBecomeTooLarge() {
        XCTAssertTrue(MailFailureEngine.tooLarge(Original(provider: "smtp", status: 552, code: "5.3.4")))
        XCTAssertTrue(MailFailureEngine.tooLarge(Original(provider: "smtp", status: 550, code: "5.2.3")))
        XCTAssertTrue(MailFailureEngine.tooLarge(Original(provider: "gmail", status: 413)))
        XCTAssertFalse(MailFailureEngine.tooLarge(Original(provider: "smtp", status: 550, code: "5.1.1")))
        let attachment = Attachment(filename: "a", mimeType: "application/pdf", data: Data(count: 300))
        XCTAssertEqual(MessageEngine.encodedSize(Draft(subject: "", body: "ab", attachments: [attachment])), 2 + 400 + 10)
    }

    func testHTMLEngine() {
        let blocked = HTMLEngine.blockingImages(#"<p>a</p><IMG alt="x" src="https://t.co/p.png"><img src="cid:logo"><img src='http://x/y.gif'>"#,
                                                label: "Bild <blockiert>")
        XCTAssertEqual(blocked, #"<p>a</p><span class="alfa-blocked">Bild &lt;blockiert&gt;</span><img src="cid:logo"><span class="alfa-blocked">Bild &lt;blockiert&gt;</span>"#)
        XCTAssertEqual(HTMLEngine.plain("<p>Caf&eacute; &amp; <b>Tee</b></p><style>x{}</style><br>zu"), "Caf\u{E9} & Tee\n\nzu")
        XCTAssertEqual(HTMLEngine.navigation(scheme: "javascript", linkActivated: true, mainFrame: true), .cancel)
        XCTAssertEqual(HTMLEngine.navigation(scheme: "https", linkActivated: true, mainFrame: true), .open)
        XCTAssertEqual(HTMLEngine.navigation(scheme: nil, linkActivated: false, mainFrame: true), .allow)
        let png = Data([0x89, 0x50, 0x00])
        XCTAssertEqual(HTMLEngine.mimeType(of: png), "image/png")
        let source = HTMLEngine.inlineSource("cid:<logo>", in: ["logo": "data:image/png;base64," + png.base64EncodedString()])
        XCTAssertEqual(source, .embedded(png, mime: "image/png"))
        XCTAssertEqual(HTMLEngine.inlineSource("cid:att", in: ["att": "2"]), .attachment("2"))
    }

    func testHTMLPlainKeepsParagraphsListsBreaksAndLinks() {
        XCTAssertEqual(HTMLEngine.plain("<p>One</p><p>Two</p>"), "One\n\nTwo")
        XCTAssertEqual(HTMLEngine.plain("<div>a</div><div><br></div><div>b</div>"), "a\n\nb")
        XCTAssertEqual(HTMLEngine.plain("a<br>b<br><br>c"), "a\nb\n\nc")
        XCTAssertEqual(HTMLEngine.plain("<ul><li>x</li><li>y</li></ul>"), "\u{2022} x\n\u{2022} y")
        XCTAssertEqual(HTMLEngine.plain("<ol><li>x</li><li>y<ul><li>z</li></ul></li></ol>"), "1. x\n2. y\n  \u{2022} z")
        XCTAssertEqual(HTMLEngine.plain("<p>wrapped\n    line\ttext</p>\n\n\n<p>next</p>"), "wrapped line text\n\nnext")
        XCTAssertEqual(HTMLEngine.plain("<a href=\"https://x.de/a?b=1&amp;c=2\">Click</a>"), "Click (https://x.de/a?b=1&c=2)")
        XCTAssertEqual(HTMLEngine.plain("<a href=\"https://x.de\">https://x.de/</a>"), "https://x.de/")
        XCTAssertEqual(HTMLEngine.plain("<a href=\"mailto:a@x.de\">a@x.de</a>"), "a@x.de")
        XCTAssertEqual(HTMLEngine.plain("<div style=\"display:none\">hidden<div>deep</div></div><p>shown</p>"), "shown")
        XCTAssertEqual(HTMLEngine.plain("<table><tr><td>A</td><td>B</td></tr><tr><td>C</td></tr></table>"), "A B\nC")
        XCTAssertEqual(HTMLEngine.plain("<pre>a\n  b</pre>"), "a\n  b")
        XCTAssertEqual(HTMLEngine.plain("x<!-- c --><script>var a = '<p>';</script>y&zwnj;&nbsp;z"), "xy z")
        XCTAssertEqual(HTMLEngine.plain("<p>Hi</p><blockquote>q1<blockquote>q2</blockquote>q3</blockquote><p>end</p>"),
                       "Hi\n\n> q1\n> > q2\n>\n> q3\n\nend")
    }

    func testHTMLPartsFoldTheQuoteLikeTheTextRule() {
        let gmail = "<div dir=\"ltr\">Hello<br></div><br><div class=\"gmail_quote\"><div class=\"gmail_attr\">On Tue, 20 Oct 2026 at 10:00, Anna &lt;anna@x.de&gt; wrote:<br></div><blockquote class=\"gmail_quote\" style=\"margin:0\"><div>old text</div><blockquote class=\"gmail_quote\"><div>older</div></blockquote></blockquote></div>"
        let folded = HTMLEngine.parts(gmail)
        XCTAssertTrue(folded.body.contains("Hello"))
        XCTAssertFalse(folded.body.contains("old text"))
        XCTAssertEqual(folded.quote?.text, "On Tue, 20 Oct 2026 at 10:00, Anna <anna@x.de> wrote:\n> old text\n> > older")
        XCTAssertEqual(folded.quote?.lines, 3)
        let apple = "<div>Hi</div><div><br></div><div>On 20 Oct 2026, at 10:00, Anna <a href=\"mailto:a@x.de\">a@x.de</a> wrote:</div><blockquote type=\"cite\"><div>old</div></blockquote>"
        let cited = HTMLEngine.parts(apple)
        XCTAssertFalse(cited.body.contains("wrote"))
        XCTAssertEqual(cited.quote?.text, "On 20 Oct 2026, at 10:00, Anna a@x.de wrote:\n> old")
        let inline = HTMLEngine.parts("<p>On Mon Anna wrote:</p><blockquote type=\"cite\">q</blockquote><p>my answer below</p>")
        XCTAssertNil(inline.quote)
        let newsletter = HTMLEngine.parts("<p>Intro</p><blockquote>What customers say</blockquote>")
        XCTAssertNil(newsletter.quote)
        let forward = HTMLEngine.parts("<p>FYI</p><div class=\"gmail_quote\">---------- Forwarded message ---------<br>From: A</div>")
        XCTAssertNil(forward.quote)
        let outlook = HTMLEngine.parts("<p>Reply</p><div id=\"appendonsend\"></div><hr><div id=\"divRplyFwdMsg\"><b>From:</b> A</div><div>old body</div>")
        XCTAssertFalse(outlook.body.contains("old body"))
        XCTAssertFalse(outlook.body.contains("<hr"))
        XCTAssertEqual(outlook.quote?.text, "From: A\nold body")
        XCTAssertEqual(HTMLEngine.parts("<p>plain</p>").body, "<p>plain</p>")
    }

    func testHTMLPartsFindAndBlockRemoteContent() {
        let remote = "<p>x</p><img src=\"https://t.example/p.gif\" alt=\"a\"><td background=\"//t.example/b.png\"><div style=\"background:url('http://t.example/c.png') red;color:blue\"></div><style>@import url(https://f.example/x.css); .a{background:url(https://t.example/d.png)}</style><link rel=\"stylesheet\" href=\"https://f.example/y.css\"><script src=\"https://s.example/z.js\"></script>"
        let parts = HTMLEngine.parts(remote)
        XCTAssertTrue(parts.remote)
        XCTAssertFalse(parts.blockedBody.contains("example"))
        XCTAssertTrue(parts.blockedBody.contains("alt=\"a\""))
        XCTAssertTrue(parts.blockedBody.contains("color:blue"))
        XCTAssertEqual(parts.body, remote)
        let local = "<p>x</p><img src=\"cid:logo\"><img src=\"data:image/png;base64,AAAA\"><a href=\"https://x.de\">l</a>"
        let safe = HTMLEngine.parts(local)
        XCTAssertFalse(safe.remote)
        XCTAssertEqual(safe.blockedBody, local)
        let card = OpenMessage(connector: "a", summary: MessageSummary(id: "1", subject: "S", from: "B"), content: .html(remote, inlineImages: [:]),
                               htmlParts: parts)
        XCTAssertTrue(card.remoteImagesBlocked(loadRemote: false))
        XCTAssertFalse(card.remoteImagesBlocked(loadRemote: true))
        let plain = OpenMessage(connector: "a", summary: MessageSummary(id: "1", subject: "S", from: "B"), content: .html(local, inlineImages: [:]),
                                htmlParts: safe)
        XCTAssertFalse(plain.remoteImagesBlocked(loadRemote: false))
    }

    func testQuotingKeepsAttributionOnOneLineAndHandlesDividers() {
        let wrapped = Quoting.split("Hi\n\nOn Tue, 20 Oct 2026 at 10:00, Anna\n<anna@x.de> wrote:\n> old\n> > older")
        XCTAssertEqual(wrapped.body, "Hi")
        XCTAssertEqual(wrapped.quote?.text, "On Tue, 20 Oct 2026 at 10:00, Anna <anna@x.de> wrote:\n> old\n> > older")
        XCTAssertEqual(wrapped.quote?.lines, 3)
        let german = Quoting.split("Ja\nAm 20.10.2026 um 10:00 Uhr schrieb Anna <a@x.de>:\n\n> alt")
        XCTAssertEqual(german.body, "Ja")
        XCTAssertEqual(german.quote?.lines, 2)
        let outlook = Quoting.split("Thanks\n\n-----Original Message-----\nFrom: A\nSent: x\n\nold")
        XCTAssertEqual(outlook.body, "Thanks")
        XCTAssertEqual(outlook.quote?.lines, 4)
        let rule = Quoting.split("Danke\n________________________________\nVon: A\nGesendet: x\nalt")
        XCTAssertEqual(rule.body, "Danke")
        XCTAssertEqual(rule.quote?.lines, 4)
        let none = Quoting.split("Von: ich\nkeine Zitate")
        XCTAssertNil(none.quote)
        XCTAssertEqual(none.body, "Von: ich\nkeine Zitate")
        XCTAssertNil(Quoting.split("-----Zwischenstrich-----\ntext").quote)
    }

    func testFlowedTextAndPartialDecoding() {
        XCTAssertEqual(MIME.unflow("Hello wor \nld again\n-- \nSig", delSp: false), "Hello wor ld again\n-- \nSig")
        XCTAssertEqual(MIME.unflow("Hello wor \nld", delSp: true), "Hello world")
        XCTAssertEqual(MIME.unflow("> aaa \n> bbb\n>\n> ccc\n\n d", delSp: false), "> aaa bbb\n>\n> ccc\n\nd")
        XCTAssertEqual(FlowedEngine.text(Data("a \nb".utf8), contentType: "text/plain; charset=utf-8; format=flowed; delsp=yes"), "ab")
        XCTAssertEqual(FlowedEngine.text(Data("a \nb".utf8), contentType: "text/plain"), "a \nb")
        XCTAssertEqual(FlowedEngine.text(Data([0x47, 0x72, 0xFC, 0xDF, 0x65]), contentType: "text/plain; charset=\"ISO-8859-1\""), "Gr\u{FC}\u{DF}e")
        XCTAssertEqual(FlowedEngine.text(Data([0x80, 0x20, 0x35]), contentType: "text/html; charset=windows-1252"), "\u{20AC} 5")
        XCTAssertEqual(MIME.decodeBase64(Data("SGVsbG8gd29ybGQ".utf8)), Data("Hello world".utf8))
        XCTAssertEqual(MIME.decodeBase64(Data("SGVsbG8gd29ybGQhX".utf8)), Data("Hello world!".utf8))
        let cut = Data([0x61, 0x62, 0xC3])
        XCTAssertEqual(MIME.truncatedString(from: cut, charset: "utf-8"), "ab")
        XCTAssertEqual(MIME.truncatedString(from: Data([0x61, 0xC3, 0xA9]), charset: "utf-8"), "a\u{E9}")
        XCTAssertEqual(MIME.truncatedString(from: Data([0x61, 0xE9]), charset: "iso-8859-1"), "a\u{E9}")
    }

    func testTextThatIsValidUTF8IsReadAsUTF8WhateverItsLabelSays() throws {
        let greeting = "Viele Gr\u{FC}\u{DF}e"
        XCTAssertEqual(FlowedEngine.text(Data(greeting.utf8), contentType: "text/plain; charset=\"iso-8859-1\""), greeting)
        XCTAssertEqual(FlowedEngine.text(Data(greeting.utf8), contentType: "text/html; charset=windows-1252"), greeting)
        let japanese = "\u{65E5}\u{672C}\u{8A9E}\u{306E}\u{30E1}\u{30FC}\u{30EB}"
        XCTAssertEqual(MIME.string(from: Data(japanese.utf8), charset: "Shift_JIS"), japanese)
        XCTAssertEqual(MIME.string(from: try XCTUnwrap(japanese.data(using: .shiftJIS)), charset: "Shift_JIS"), japanese)
        XCTAssertEqual(MIME.string(from: try XCTUnwrap(japanese.data(using: .iso2022JP)), charset: "ISO-2022-JP"), japanese)
        XCTAssertEqual(MIME.string(from: Data([0x47, 0x72, 0xFC, 0xDF, 0x65]), charset: "iso-8859-1"), "Gr\u{FC}\u{DF}e")
        XCTAssertEqual(MIME.string(from: Data("Gr=FC=DFe".utf8), charset: "iso-8859-1"), "Gr=FC=DFe")
        XCTAssertEqual(MIME.decodeEncodedWords("=?ISO-2022-JP?B?" + (japanese.data(using: .iso2022JP)?.base64EncodedString() ?? "") + "?="),
                       japanese)
    }

    func testIMAPSummariesCarryAPreviewFetchedOncePerBodySection() async throws {
        let seen = Locked<[String]>([])
        let envelope = "ENVELOPE (\"Wed, 17 Jul 1996 02:23:25 -0700 (PDT)\" \"Kaese\" ((\"T\" NIL \"g\" \"x.test\")) ((\"T\" NIL \"g\" \"x.test\")) ((\"T\" NIL \"g\" \"x.test\")) ((NIL NIL \"me\" \"x.test\")) NIL NIL NIL \"<B1@x.test>\")"
        let structure = "BODYSTRUCTURE (\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"QUOTED-PRINTABLE\" 10 1)"
        let stream = scriptedServer { tag, line in
            seen.with { $0.append(line) }
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"] }
            if line.contains("BODY.PEEK[1]") {
                return ["* 1 FETCH (UID 5 BODY[1]<0> {28}\r\nHallo Welt, sch=C3=B6n da=C3)", "\(tag) OK done"]
            }
            if line.contains("FETCH") {
                return ["* 1 FETCH (UID 5 FLAGS (\\Seen) INTERNALDATE \"17-Jul-1996 02:44:25 -0700\" RFC822.SIZE 1 \(envelope) \(structure))",
                        "* 2 FETCH (UID 6 FLAGS () INTERNALDATE \"17-Jul-1996 02:44:25 -0700\" RFC822.SIZE 1 \(envelope) \(structure))",
                        "\(tag) OK done"]
            }
            return nil
        }
        let found = try await imapClient(stream).fetchSummaries(folderID: "INBOX", ids: ["7:5:INBOX", "7:6:INBOX"])
        XCTAssertEqual(found.first { $0.id == "7:5:INBOX" }?.snippet, "Hallo Welt, sch\u{F6}n da")
        XCTAssertEqual(found.first { $0.id == "7:6:INBOX" }?.snippet, "")
        let fetches = seen.with { $0.filter { $0.contains("BODY.PEEK[1]") } }
        XCTAssertEqual(fetches.count, 1)
        XCTAssertTrue(fetches[0].contains("<0.4096>"))
        XCTAssertEqual(IMAPSMTPClient.snippet("<style>p{}</style><p>Hallo</p><p>Welt</p>", html: true), "Hallo\n\nWelt")
    }

    @MainActor
    func testMailboxStoreLoadsPageAndKeepsItInTheMirror() async throws {
        let rig = try Rig()
        try await rig.mailbox.refreshFolders("a")
        XCTAssertEqual(rig.mailbox.folders("a").map(\.id), ["INBOX", "Archive", "Trash", Folder.starredID])
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 1)
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").first?.subject, "Hello")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 1)
        XCTAssertNotNil(rig.mailbox.lastSync("a", folder: "INBOX"))
        XCTAssertEqual(rig.mailbox.searchLocal("a", query: "Hell").count, 1)
        let hits = await rig.mailbox.searchOpen("a", query: "Hello", excluding: ["Trash"])
        XCTAssertEqual(hits.count, 1)
        try await rig.mailbox.setFlags("a", messageID: "1:1:INBOX", add: [.seen], remove: [])
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 0)
    }

    @MainActor
    func testMailboxStoreMapsFailuresAndMovesMessages() async throws {
        let rig = try Rig()
        try await rig.mailbox.refreshFolders("a")
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let landed = try await rig.mailbox.archive("a", messageID: "1:1:INBOX")
        XCTAssertEqual(landed, "1:1:Archive")
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").isEmpty)
        rig.transport.failure.with { $0 = MailFailure.timeout }
        do {
            _ = try await rig.mailbox.body("a", messageID: "x")
            XCTFail()
        } catch {
            guard case .provider(let hint) = error else { return XCTFail() }
            XCTAssertEqual(hint.text, MessageTextKey.offline.rawValue)
        }
        rig.access.connected = false
        do {
            _ = try await rig.mailbox.body("a", messageID: "x")
            XCTFail()
        } catch {
            XCTAssertEqual(error, .notConnected("a"))
        }
    }

    @MainActor
    func testBodyIsKeptLocallyAndReadOffline() async throws {
        let rig = try Rig()
        try await rig.mailbox.refreshFolders("a")
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let first = try await rig.mailbox.body("a", messageID: "1:1:INBOX")
        XCTAssertEqual(first.text, "plain text")
        rig.transport.failure.with { $0 = MailFailure.timeout }
        rig.access.connected = false
        let again = try await rig.mailbox.body("a", messageID: "1:1:INBOX")
        XCTAssertEqual(again, first)
        XCTAssertEqual(rig.transport.calls.with { $0.filter { $0 == "fetchBody" }.count }, 1)
    }

    @MainActor
    func testOutboxQueuesOnTransientFailureAndSendsAfterSync() async throws {
        let rig = try Rig()
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        let outcome = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b", bodyHTML: "<p>b</p>"))
        guard case .queued(let id) = outcome else { return XCTFail() }
        XCTAssertEqual(rig.outbox.outbox.count, 1)
        let reopened = OutboxStore(access: rig.access, database: rig.database, events: rig.events)
        XCTAssertEqual(reopened.outbox.first?.draft.bodyHTML, "<p>b</p>")
        XCTAssertEqual(reopened.outbox.first?.messageID, rig.outbox.outbox.first?.messageID)
        rig.transport.failure.with { $0 = nil }
        await rig.outbox.pass("a")
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("send") })
        XCTAssertNil(OutboxStore(access: rig.access, database: rig.database, events: rig.events).outbox.first { $0.id == id })
    }

    @MainActor
    func testOutboxRejectionStaysFailedUntilResent() async throws {
        let rig = try Rig()
        rig.transport.failure.with { $0 = MailFailure.smtpRejected(550, "5.1.1 no such user") }
        guard case .queued(let id) = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b")) else {
            return XCTFail()
        }
        guard case .failed = rig.outbox.outbox.first?.state else { return XCTFail() }
        rig.transport.failure.with { $0 = nil }
        let outcome = await rig.outbox.resend(id, Draft(to: "x@y.de", subject: "s", body: "fixed"), draftID: nil)
        XCTAssertEqual(outcome, .sent)
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
    }

    @MainActor
    func testATransientFailureAfterSavingKeepsExactlyOneMirrorRowUntilTheRetrySends() async throws {
        let (rig, _) = try await draftRig(count: 3, separateIDs: true)
        rig.transport.sendDraftFailure.with { $0 = MailFailure.connectionClosed }
        let outcome = await rig.outbox.sendDraft("a", draftID: "draft:1:0:Drafts", mirrorID: "1:0:Drafts",
                                                 Draft(to: "x@y.de", subject: "s", body: "b"))
        guard case .queued = outcome else { return XCTFail() }
        XCTAssertEqual(rig.mailbox.draftIDs("a"), ["1:1:Drafts", "1:2:Drafts", "1:9:Drafts"])
        XCTAssertEqual(rig.outbox.outbox.first?.mirrorID, "1:9:Drafts")
        rig.transport.sendDraftFailure.with { $0 = MailFailure.connectionClosed }
        await rig.outbox.pass("a")
        XCTAssertEqual(rig.mailbox.draftIDs("a"), ["1:1:Drafts", "1:2:Drafts", "1:10:Drafts"])
        rig.transport.sendDraftFailure.with { $0 = nil }
        await rig.outbox.pass("a")
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertEqual(rig.mailbox.draftIDs("a"), ["1:1:Drafts", "1:2:Drafts"])
    }

    @MainActor
    func testOutboxVerifiesBeforeResending() async throws {
        let rig = try Rig()
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        _ = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b"))
        rig.transport.failure.with { $0 = nil }
        rig.transport.wasSentAnswer.with { $0 = true }
        rig.transport.calls.with { $0 = [] }
        await rig.outbox.pass("a")
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertFalse(rig.transport.calls.with { $0.contains("send") })
    }

    @MainActor
    func testASentMailIsFiledIntoTheSentFolderOnlyAfterSmtpSucceeds() async throws {
        let rig = try Rig()
        rig.transport.folderList.with { $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Sent", name: "Sent", role: .sent)] }
        try await rig.mailbox.refreshFolders("a")
        rig.transport.failure.with { $0 = MailFailure.smtpRejected(550, "5.1.1 no such user") }
        _ = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b"))
        XCTAssertTrue(rig.transport.filed.with { $0.isEmpty })
        rig.transport.failure.with { $0 = nil }
        let outcome = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b"))
        XCTAssertEqual(outcome, .sent)
        XCTAssertEqual(rig.transport.filed.with { $0 }, ["Sent"])
    }

    func testARefusedUploadIsReadAsAFullMailboxOnlyWhenTheServerSaysSo() async throws {
        let stream = scriptedServer { tag, line in
            line.contains("APPEND") ? ["\(tag) NO [OVERQUOTA] Quota exceeded"] : nil
        }
        do {
            _ = try await imapClient(stream).saveDraft(Draft(to: "x@y.de", subject: "s", body: "b"), replacing: nil, into: "Drafts")
            XCTFail("the server refused the upload")
        } catch {
            let reply = MailFailureEngine.classify(error)
            XCTAssertEqual(reply.kind, .rejected)
            XCTAssertTrue(MailFailureEngine.mailboxFull(reply.original))
        }
        XCTAssertTrue(MailFailureEngine.mailboxFull(MailFailureEngine.classify(MailFailure.serverRejected("NO Quota exceeded")).original))
        XCTAssertFalse(MailFailureEngine.mailboxFull(MailFailureEngine.classify(MailFailure.serverRejected("NO [CANNOT] not here")).original))
        XCTAssertFalse(MailFailureEngine.mailboxFull(MailFailureEngine.classify(MailFailure.timeout).original))
    }

    @MainActor
    func testAFailedDraftSaveSaysWhyAndAFullMailboxIsCalledFull() async throws {
        let (rig, state) = try await draftRig(count: 1, separateIDs: false)
        let fresh = try XCTUnwrap(state.compose())
        state.edit(fresh) { $0.subject = "Neu" }
        rig.transport.failure.with { $0 = MailFailure.serverRejected("NO [OVERQUOTA] Quota exceeded") }
        await state.save(fresh)
        XCTAssertEqual(state.draft(fresh)?.saveFailureReason, .mailboxFull)
        rig.transport.failure.with { $0 = MailFailure.serverRejected("NO [CANNOT] not here") }
        await state.save(fresh)
        XCTAssertEqual(state.draft(fresh)?.saveFailureReason, .rejected(reply: "NO [CANNOT] not here"))
        rig.transport.failure.with { $0 = MailFailure.timeout }
        await state.save(fresh)
        XCTAssertEqual(state.draft(fresh)?.saveFailureReason, .unreachable)
        rig.transport.failure.with { $0 = nil }
        await state.save(fresh)
        XCTAssertNil(state.draft(fresh)?.saveFailureReason)
    }

    @MainActor
    func testAMailWhoseSentCopyIsRefusedStillCountsAsSentAndTheUserIsTold() async throws {
        let rig = try Rig()
        rig.transport.folderList.with { $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Sent", name: "Sent", role: .sent)] }
        try await rig.mailbox.refreshFolders("a")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await state.start()
        rig.transport.fileSentFailure.with { $0 = MailFailure.serverRejected("NO [OVERQUOTA] Quota exceeded") }
        let full = try XCTUnwrap(state.compose())
        state.edit(full) { $0.to = "x@y.de"; $0.subject = "s" }
        await state.send(full)
        try await wait { state.toast?.kind == .sentCopyFailed(full: true) }
        XCTAssertEqual(state.toast?.kind, .sentCopyFailed(full: true))
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(rig.transport.filed.with { $0.isEmpty })
        rig.transport.fileSentFailure.with { $0 = MailFailure.timeout }
        let other = try XCTUnwrap(state.compose())
        state.edit(other) { $0.to = "x@y.de"; $0.subject = "s" }
        await state.send(other)
        try await wait { state.toast?.kind == .sentCopyFailed(full: false) }
        XCTAssertEqual(state.toast?.kind, .sentCopyFailed(full: false))
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
    }

    @MainActor
    func testAnUncheckableSentFolderLeavesTheMailUnverifiedUntilTheUserConfirms() async throws {
        let rig = try Rig()
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        _ = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b"))
        rig.transport.failure.with { $0 = nil }
        rig.transport.wasSentFailure.with { $0 = MailFailure.folderNotFound("sent") }
        rig.transport.calls.with { $0 = [] }
        await rig.outbox.pass("a")
        guard case .unverified = rig.outbox.outbox.first?.state, let id = rig.outbox.outbox.first?.id else { return XCTFail() }
        XCTAssertEqual(rig.outbox.outbox.first?.state.offersRowActions, false)
        XCTAssertFalse(rig.transport.calls.with { $0.contains("send") })
        let reopened = OutboxStore(access: rig.access, database: rig.database, events: rig.events)
        guard case .unverified = reopened.outbox.first?.state else { return XCTFail() }
        await rig.outbox.pass("a")
        XCTAssertEqual(rig.outbox.outbox.count, 1)
        await rig.outbox.confirm(id)
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("send") })
    }

    @MainActor
    func testQueuedMailLeavesEvenWhenTheMirrorPassFails() async throws {
        let rig = try Rig()
        let stock = rig.access.records(.mailboxes, as: Mailbox.self)
        stock.apply(connector: "a", records: [Mailbox(id: "a/INBOX", connector: "a", name: "INBOX", role: "inbox")], at: Date())
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        guard case .queued = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b")) else { return XCTFail() }
        rig.transport.failure.with { $0 = nil }
        rig.transport.failListing.with { $0 = true }
        let events = rig.events.stream
        rig.access.emit(.syncFinished(.mail, "a"))
        for await event in events {
            if case .syncFailed("a", _) = event { break }
        }
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(rig.transport.calls.with { $0.contains("send") })
    }

    @MainActor
    func testSyncEventsFillFoldersAndRemovalPurges() async throws {
        let rig = try Rig()
        let stock = rig.access.records(.mailboxes, as: Mailbox.self)
        stock.apply(connector: "a", records: [Mailbox(id: "a/INBOX", connector: "a", name: "INBOX", role: "inbox")], at: Date())
        try await Task.sleep(for: .milliseconds(100))
        rig.access.emit(.syncFinished(.mail, "a"))
        for _ in 0..<50 where rig.mailbox.messages("a", folder: "INBOX").isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(rig.mailbox.folders("a").map(\.id), ["INBOX", Folder.starredID])
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 1)
        rig.access.emit(.connectorRemoved("a"))
        for _ in 0..<50 where !rig.mailbox.folders("a").isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(rig.mailbox.folders("a").isEmpty)
    }

    @MainActor
    func testPurgeNeedsTheCapabilityCheck() async throws {
        let rig = try Rig()
        XCTAssertFalse(rig.mailbox.canPurge("a"))
        await rig.mailbox.checkPurge("a")
        XCTAssertTrue(rig.mailbox.canPurge("a"))
    }

    @MainActor
    func testSavingAFailedSendAsDraftRemovesItFromTheOutboxSoTheMailCannotGoOutTwice() async throws {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.to = "x@y.de"; $0.subject = "s" }
        rig.transport.failure.with { $0 = MailFailure.smtpRejected(550, "5.1.1 no such user") }
        await state.send(id)
        guard case .sendFailed = state.draft(id)?.state else { return XCTFail() }
        let rowID = try XCTUnwrap(rig.outbox.outbox.first?.id.uuidString)
        rig.transport.failure.with { $0 = nil }
        rig.transport.calls.with { $0 = [] }
        await state.closeDraft(id)
        XCTAssertEqual(state.toast?.kind, .notSentInDrafts)
        XCTAssertTrue(rig.outbox.outbox.isEmpty)
        XCTAssertTrue(state.outbox.isEmpty)
        XCTAssertNil(state.draft(id)?.outboxID)
        await state.resendQueued(rowID)
        await rig.outbox.pass("a")
        XCTAssertFalse(rig.transport.calls.with { $0.contains("send") || $0.contains("sendDraft") })
    }

    @MainActor
    func testATypingPauseSavesTheDraftAtTheProviderAndKeepsALocalCopy() async throws {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .milliseconds(30), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "Hello" }
        XCTAssertEqual(rig.outbox.keptDrafts.map(\.id), [id])
        for _ in 0..<100 { if case .saved = state.draft(id)?.state { break }; try await Task.sleep(for: .milliseconds(20)) }
        guard case .saved = state.draft(id)?.state else { return XCTFail() }
        XCTAssertNotNil(state.draft(id)?.remoteID)
        XCTAssertEqual(rig.outbox.keptDrafts.first?.remoteID, state.draft(id)?.remoteID)
    }

    @MainActor
    func testKeptDraftsComeBackAsOpenCardsAndGoWhenSentOrDiscarded() async throws {
        let rig = try Rig()
        let first = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await first.start()
        let id = try XCTUnwrap(first.compose())
        first.edit(id) { $0.subject = "Keep me"; $0.to = "x@y.de" }
        let second = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                                autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await second.start()
        XCTAssertEqual(second.draft(id)?.draft.subject, "Keep me")
        XCTAssertEqual(second.draft(id)?.connector, "a")
        XCTAssertTrue(second.stack.contains(.draft(id)))
        await second.deleteDraft(id)
        XCTAssertTrue(rig.outbox.keptDrafts.isEmpty)
        let third = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await third.start()
        XCTAssertNil(third.draft(id))
    }

    @MainActor
    func testFlushingOnQuitSavesPendingDraftsWithinTheLimit() async throws {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "Pending" }
        await state.flushDrafts(within: .seconds(5))
        guard case .saved = state.draft(id)?.state else { return XCTFail() }
        XCTAssertNotNil(rig.outbox.keptDrafts.first?.remoteID)
    }

    @MainActor
    func testSameMessageIDInTwoMailboxesStaysApart() async throws {
        let rig = try Rig()
        _ = rig.addMailbox("b", prefix: "1")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        await state.open("1:1:INBOX", pin: true)
        XCTAssertEqual(state.card("1:1:INBOX")?.connector, "a")
        await state.selectAccount("b")
        XCTAssertNil(state.card("1:1:INBOX"))
        await state.open("1:1:INBOX")
        XCTAssertEqual(state.card("1:1:INBOX")?.connector, "b")
        XCTAssertEqual(state.cards.filter { $0.id == "1:1:INBOX" }.map(\.connector).sorted(), ["a", "b"])
        XCTAssertEqual(state.card("1:1:INBOX")?.content, .text("plain text"))
        state.toggleRecipients("1:1:INBOX")
        XCTAssertEqual(state.card("1:1:INBOX")?.recipientsExpanded, true)
        XCTAssertEqual(state.cards.first { $0.connector == "a" }?.recipientsExpanded, false)
        state.close("1:1:INBOX")
        XCTAssertNil(state.card("1:1:INBOX"))
        XCTAssertEqual(state.cards.map(\.connector), ["a"])
        await state.selectAccount("a")
        XCTAssertEqual(state.card("1:1:INBOX")?.connector, "a")
        XCTAssertEqual(state.frontRef, .message("1:1:INBOX"))
        state.drop("1:1:INBOX", in: "b")
        XCTAssertEqual(state.card("1:1:INBOX")?.connector, "a")
        XCTAssertEqual(state.stackCount, 1)
    }

    @MainActor
    func testRemovingTheOpenMailboxRestoresTheNextAndDropsItsCards() async throws {
        let rig = try Rig()
        let second = rig.addMailbox("b", prefix: "2")
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        await state.open("1:1:INBOX", pin: true)
        await state.selectAccount("b")
        await state.open("2:1:INBOX")
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "Kept" }
        rig.access.connectorList.removeAll { $0.id == "b" }
        await state.refreshAccounts()
        XCTAssertEqual(state.selectedConnector, "a")
        XCTAssertEqual(state.stackOrder, [.message("1:1:INBOX")])
        XCTAssertTrue(state.cards.allSatisfy { $0.connector == "a" })
        XCTAssertNil(state.draft(id))
        XCTAssertTrue(second.calls.with { $0.contains("saveDraft") })
        XCTAssertTrue(state.parked.isEmpty)
    }

    @MainActor
    func testArchivingTheOpenMailSelectsTheNextAndFailureBringsTheRowBack() async throws {
        let rig = try Rig()
        rig.fill("INBOX", count: 3, from: Date())
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        XCTAssertEqual(state.rows.map(\.id), ["1:0:INBOX", "1:1:INBOX", "1:2:INBOX"])
        await state.open("1:1:INBOX")
        await state.archive("1:1:INBOX")
        XCTAssertEqual(state.rows.map(\.id), ["1:0:INBOX", "1:2:INBOX"])
        XCTAssertEqual(state.selectedMessage, "1:2:INBOX")
        XCTAssertEqual(state.toast?.kind, .archived)
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        await state.trash("1:0:INBOX")
        XCTAssertEqual(state.rows.map(\.id), ["1:0:INBOX", "1:2:INBOX"])
        XCTAssertEqual(state.toast?.kind, .deleteFailed)
    }

    @MainActor
    func testMovesUseTheServerFolderNotTheLocalStarredFolder() {
        let mail = MessageSummary(id: "a", threadID: "t", subject: "S", from: "Anna", receivedAt: Date(), flags: [], folderIDs: ["INBOX"])
        XCTAssertEqual(InboxState.serverFolder(Folder.starredID, of: mail), "INBOX")
        XCTAssertEqual(InboxState.serverFolder("Archive", of: mail), "Archive")
        XCTAssertNil(InboxState.serverFolder(nil, of: mail))
    }

    @MainActor
    func testContactsPersistAndSuggest() throws {
        let suite = "mail.tests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let contacts = ContactState(book: ContactStore(defaults: defaults))
        XCTAssertEqual(contacts.save(name: "Ann", address: "ann@x.de"), .contactSaved("Ann"))
        XCTAssertEqual(contacts.save(name: "Ann", address: "ANN@x.de"), .contactExists("Ann"))
        XCTAssertEqual(ContactState(book: ContactStore(defaults: defaults)).items.count, 1)
        defaults.removePersistentDomain(forName: suite)
    }

    private static let epoch = Date(timeIntervalSince1970: 1_800_000_000)

    @MainActor
    private func mirrored(_ range: MailboxRange = .days30) throws -> Rig {
        try Rig(range: range, now: { MailTests.epoch })
    }

    @MainActor
    private func started(_ rig: Rig) async -> InboxState {
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState())
        await state.start()
        return state
    }

    @MainActor
    private func wait(_ condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
    }

    func testMirrorEnginePlansByIdsAndOrdersByDateThenId() {
        let plan = MirrorEngine.plan(stored: ["a", "b", "c"], listed: ["d", "b", "a"])
        XCTAssertEqual(plan, MirrorEngine.Plan(gone: ["c"], unknown: ["d"], known: ["b", "a"]))
        func message(_ id: String, _ date: Date?) -> MessageSummary {
            MessageSummary(id: id, subject: id, from: "", receivedAt: date)
        }
        let order = MirrorEngine.sorted([message("a", nil), message("b", Self.epoch), message("c", Self.epoch),
                                         message("d", Self.epoch.addingTimeInterval(5)), message("e", nil)])
        XCTAssertEqual(order.map(\.id), ["d", "c", "b", "e", "a"])
        XCTAssertEqual(MirrorEngine.chunks(Array(0..<5), size: 2), [[0, 1], [2, 3], [4]])
        XCTAssertEqual(MirrorEngine.cutoff(.days30, reach: Self.epoch.addingTimeInterval(-86_400 * 40), now: Self.epoch),
                       Self.epoch.addingTimeInterval(-86_400 * 40))
        XCTAssertNil(MirrorEngine.cutoff(.all, reach: Self.epoch, now: Self.epoch))
        XCTAssertEqual(UIDSetEngine.text([9, 5, 6, 7, 1, 1]), "1,5:7,9")
    }

    @MainActor
    func testLaterPassFetchesOnlyUnknownIdsDropsGoneOnesAndKeepsOrder() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 200, from: Self.epoch)
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertFalse(rig.mailbox.canLoadOlder("a", folder: "INBOX"))
        var current = rig.transport.corpus.with { $0["INBOX"] ?? [] }
        let fresh = MessageSummary(id: "1:new:INBOX", threadID: "n", subject: "New", from: "Ben", receivedAt: Self.epoch.addingTimeInterval(60),
                                   flags: [], folderIDs: ["INBOX"])
        current.insert(fresh, at: 0)
        current.remove(at: 4)
        rig.transport.corpus.with { $0["INBOX"] = current }
        rig.transport.chunks.with { $0 = [] }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let page = rig.mailbox.messages("a", folder: "INBOX")
        XCTAssertEqual(rig.transport.chunks.with { $0 }, [1])
        XCTAssertEqual(page.count, 200)
        XCTAssertEqual(page.first?.id, "1:new:INBOX")
        XCTAssertFalse(page.contains { $0.id == "1:3:INBOX" })
        XCTAssertEqual(page.map(\.id), MirrorEngine.sorted(page).map(\.id))
        try await rig.mailbox.loadOlder("a", folder: "INBOX")
        XCTAssertEqual(rig.transport.chunks.with { $0 }, [1])
    }

    @MainActor
    func testIdsDecideNotDatesTiesNilDatesAndMovedOldMailStay() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        func message(_ id: Int, _ date: Date?) -> MessageSummary {
            MessageSummary(id: "1:\(id):INBOX", threadID: "t", subject: "S\(id)", from: "A", receivedAt: date, flags: [.seen],
                           folderIDs: ["INBOX"])
        }
        let tie = Self.epoch.addingTimeInterval(-100)
        rig.transport.corpus.with {
            $0["INBOX"] = [message(5, tie), message(4, tie), message(3, tie), message(9, Self.epoch.addingTimeInterval(-20 * 86_400)),
                           message(2, nil)]
        }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let first = rig.mailbox.messages("a", folder: "INBOX")
        XCTAssertEqual(first.map(\.id), ["1:5:INBOX", "1:4:INBOX", "1:3:INBOX", "1:9:INBOX", "1:2:INBOX"])
        rig.transport.chunks.with { $0 = [] }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let second = rig.mailbox.messages("a", folder: "INBOX")
        XCTAssertEqual(second.map(\.id), first.map(\.id))
        XCTAssertTrue(rig.transport.chunks.with { $0.isEmpty })
    }

    @MainActor
    func testFailedPassKeepsEveryChunkFetchedBeforeTheFailure() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 450, from: Self.epoch)
        rig.transport.failAfterChunks.with { $0 = 2 }
        do {
            try await rig.mailbox.refresh("a", folder: "INBOX")
            XCTFail("must throw")
        } catch {
            guard case .provider = error else { return XCTFail() }
        }
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 400)
        XCTAssertNotNil(rig.mailbox.lastSync("a", folder: "INBOX"))
        rig.transport.failAfterChunks.with { $0 = nil }
        rig.transport.chunks.with { $0 = [] }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let rest = rig.mailbox.messages("a", folder: "INBOX")
        XCTAssertEqual(rest.count, 450)
        XCTAssertEqual(rig.transport.chunks.with { $0 }, [50])
    }

    @MainActor
    func testOnePassPerFolderAtATimeAndRequestsDuringItShareOneFollowUpPass() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 10, from: Self.epoch)
        rig.transport.holds.with { $0 = ["refreshFlags"] }
        let one = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        rig.fill("INBOX", count: 11, from: Self.epoch)
        let two = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        let three = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(rig.transport.listings.with { $0.count }, 1)
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 10)
        rig.transport.release()
        try await one.value
        try await two.value
        try await three.value
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 11)
        XCTAssertEqual(rig.transport.listings.with { $0.count }, 2)
    }

    @MainActor
    func testPassNeverOverwritesChangesMadeWhileItRuns() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 5, from: Self.epoch, flags: [])
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let ids = rig.mailbox.messages("a", folder: "INBOX").map(\.id)
        rig.transport.serverFlags.with { flags in ids.forEach { flags[$0] = [] } }
        rig.transport.holds.with { $0 = ["refreshFlags"] }
        let running = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        try await rig.mailbox.setFlags("a", messageID: ids[0], add: [.seen], remove: [])
        try await rig.mailbox.archive("a", messageID: ids[1])
        rig.transport.release()
        _ = try await running.value
        let after = rig.mailbox.messages("a", folder: "INBOX")
        XCTAssertEqual(after.count, 4)
        XCTAssertTrue(try XCTUnwrap(after.first { $0.id == ids[0] }).flags.contains(.seen))
        XCTAssertFalse(after.contains { $0.id == ids[1] })
    }

    @MainActor
    func testFlagRefreshAppliesServerFlagsAndPassesTheStoredCursorBack() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 3, from: Self.epoch, flags: [])
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 3)
        rig.transport.serverFlags.with { $0["1:1:INBOX"] = [.seen] }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 2)
        XCTAssertEqual(rig.transport.cursors.with { $0 }, [nil, "c1"])
    }

    @MainActor
    func testSyncOfOneMailboxDoesNotWaitForALongPassOfAnother() async throws {
        let rig = try mirrored()
        let other = rig.addMailbox("b", prefix: "2")
        rig.fill("INBOX", count: 5, from: Self.epoch)
        let stock = rig.access.records(.mailboxes, as: Mailbox.self)
        stock.apply(connector: "a", records: [Mailbox(id: "a/INBOX", connector: "a", name: "INBOX", role: "inbox")], at: Date())
        stock.apply(connector: "b", records: [Mailbox(id: "b/INBOX", connector: "b", name: "INBOX", role: "inbox")], at: Date())
        try await Task.sleep(for: .milliseconds(100))
        rig.transport.holds.with { $0 = ["listIDs"] }
        rig.access.emit(.syncFinished(.mail, "a"))
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        rig.access.emit(.syncFinished(.mail, "b"))
        try await wait { !rig.mailbox.messages("b", folder: "INBOX").isEmpty }
        XCTAssertEqual(rig.mailbox.messages("b", folder: "INBOX").count, 1)
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").isEmpty)
        XCTAssertEqual(other.calls.with { $0.filter { $0 == "listIDs" }.count }, 1)
        rig.transport.release()
        try await wait { !rig.mailbox.messages("a", folder: "INBOX").isEmpty }
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 5)
    }

    @MainActor
    func testChangingTheRangeStartsANewPassAndPrunesWhatFellOut() async throws {
        let rig = try mirrored(.year)
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 400, from: Self.epoch, step: -86_400)
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 366)
        rig.chosen.with { $0 = .days30 }
        let before = rig.transport.listings.with { $0.count }
        await rig.mailbox.rangeChanged("a")
        XCTAssertEqual(rig.transport.listings.with { $0.count }, before + 1)
        XCTAssertEqual(rig.transport.listings.with { $0.last?.since }, Self.epoch.addingTimeInterval(-30 * 86_400))
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 31)
        rig.chosen.with { $0 = .all }
        await rig.mailbox.rangeChanged("a")
        XCTAssertNil(rig.transport.listings.with { $0.last?.since })
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 400)
        XCTAssertFalse(rig.mailbox.canLoadOlder("a", folder: "INBOX"))
    }

    @MainActor
    func testAttachmentsAreKeptOnDiskAndLeaveWithTheirMailOrAccount() async throws {
        let rig = try mirrored(.year)
        let base = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let setting = Locked(MailStoreSettings(attachments: true))
        let store = MailboxStore(access: rig.access, database: rig.database, outbox: rig.outbox, events: rig.events,
                                 now: { Self.epoch }, range: { _ in rig.chosen.with { $0 } },
                                 attachmentDirectory: base, attachmentSettings: { setting.with { $0 } })
        try await store.refreshFolders("a")
        rig.transport.corpus.with {
            $0["INBOX"] = (0..<40).map { index in
                MessageSummary(id: "1:\(index):INBOX", threadID: "t\(index)", subject: "N \(index)", from: "Anna",
                               fromRaw: "Anna <anna@example.com>", toRaw: "me@example.com", snippet: "s",
                               receivedAt: Self.epoch.addingTimeInterval(Double(index) * -86_400), flags: [.seen], folderIDs: ["INBOX"],
                               attachmentCount: 1,
                               attachments: [AttachmentInfo(id: "2", filename: "a.pdf", mimeType: "application/pdf", sizeBytes: 1)],
                               messageIDHeader: "<m\(index)@x>")
            }
        }
        try await store.refresh("a", folder: "INBOX")
        await store.storeAttachments("a")
        XCTAssertEqual(store.attachments.files().count, 40)
        let fetched = { rig.transport.calls.with { $0.filter { $0 == "attachment" }.count } }
        XCTAssertEqual(fetched(), 40)
        let served = try await store.attachment("a", messageID: "1:3:INBOX", attachmentID: "2")
        XCTAssertEqual(served, Data([1]))
        XCTAssertEqual(fetched(), 40)
        let root = try XCTUnwrap(store.attachments.root())
        let outside = try XCTUnwrap(store.attachments.files().first { $0.message == "1:39:INBOX" })
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(outside.path).path))
        rig.chosen.with { $0 = .days30 }
        await store.rangeChanged("a")
        XCTAssertEqual(store.attachments.files().count, 31)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(outside.path).path))
        XCTAssertEqual(store.messages("a", folder: "INBOX").count, 31)
        try await store.trash("a", messageID: "1:1:INBOX")
        XCTAssertEqual(store.attachments.files().count, 30)
        XCTAssertFalse(store.attachments.files().contains { $0.message == "1:1:INBOX" })
        setting.with { $0.attachments = false }
        await store.settleAttachments()
        XCTAssertTrue(store.attachments.files().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
        setting.with { $0.attachments = true }
        await store.settleAttachments()
        try await wait { store.attachments.files().count == 30 }
        XCTAssertEqual(store.attachments.files().count, 30)
        rig.access.emit(.connectorRemoved("a"))
        try await wait { store.attachments.files().isEmpty }
        XCTAssertTrue(store.attachments.files().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(AttachmentFileEngine.connectorDirectory("a")).path))
    }

    @MainActor
    func testRangeChangeWaitsForARunningPassAndThenRunsItsOwn() async throws {
        let rig = try mirrored(.year)
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 400, from: Self.epoch, step: -86_400)
        try await rig.mailbox.refresh("a", folder: "INBOX")
        rig.transport.holds.with { $0 = ["listIDs"] }
        let running = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        rig.chosen.with { $0 = .days30 }
        let change = Task { @MainActor in await rig.mailbox.rangeChanged("a") }
        try await Task.sleep(for: .milliseconds(50))
        rig.transport.release()
        _ = try await running.value
        await change.value
        XCTAssertEqual(rig.transport.listings.with { $0.last?.since }, Self.epoch.addingTimeInterval(-30 * 86_400))
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 31)
    }

    @MainActor
    func testPassDeletesOnlyAfterTheReplacementsAreStoredAndRefusesSuspiciousWipes() async throws {
        let clock = Locked(Self.epoch)
        let rig = try Rig(range: .days30, now: { clock.with { $0 } })
        try await rig.mailbox.refreshFolders("a")
        func stored() -> Set<String> { Set(rig.mailbox.messages("a", folder: "INBOX").map(\.id)) }
        func refusals(_ store: MailboxStore) async throws -> Int {
            let events = rig.events.stream
            try await store.refresh("a", folder: "INBOX")
            rig.events.emit(.syncFinished("end"))
            var count = 0
            for await event in events {
                if event == .syncFinished("end") { break }
                if event == .refused("a", folder: "INBOX") { count += 1 }
            }
            return count
        }
        rig.fill("INBOX", count: 30, from: Self.epoch)
        rig.transport.validity.with { $0 = "1" }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let old = stored()
        XCTAssertEqual(old.count, 30)
        let replacements = (0..<25).map { index in
            MessageSummary(id: "2:\(index):INBOX", threadID: "n\(index)", subject: "New", from: "A",
                           receivedAt: Self.epoch.addingTimeInterval(-Double(index) * 3_600), flags: [.seen], folderIDs: ["INBOX"])
        }
        rig.transport.corpus.with { $0["INBOX"] = replacements }
        rig.transport.validity.with { $0 = "2" }
        rig.transport.failAfterChunks.with { $0 = 0 }
        do {
            try await rig.mailbox.refresh("a", folder: "INBOX")
            XCTFail("must throw")
        } catch {
            guard case .provider = error else { return XCTFail() }
        }
        XCTAssertEqual(stored(), old)
        rig.transport.failAfterChunks.with { $0 = nil }
        rig.transport.corpus.with { $0["INBOX"] = [] }
        rig.transport.validity.with { $0 = "3" }
        let first = try await refusals(rig.mailbox)
        XCTAssertEqual(first, 1)
        XCTAssertEqual(stored(), old)
        let again = try await refusals(rig.mailbox)
        XCTAssertEqual(again, 0)
        XCTAssertEqual(stored(), old)
        rig.transport.corpus.with { $0["INBOX"] = replacements }
        rig.transport.validity.with { $0 = "2" }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(stored(), Set(replacements.map(\.id)))
        rig.transport.corpus.with { $0["INBOX"] = [] }
        let empty = try await refusals(rig.mailbox)
        XCTAssertEqual(empty, 1)
        XCTAssertEqual(stored().count, 25)
        let restarted = MailboxStore(access: rig.access, database: rig.database, outbox: rig.outbox, events: rig.events,
                                     now: { clock.with { $0 } }, range: { _ in .days30 })
        let confirmed = try await refusals(restarted)
        XCTAssertEqual(confirmed, 0)
        XCTAssertTrue(stored().isEmpty)
        rig.fill("INBOX", count: 25, from: Self.epoch)
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(stored().count, 25)
        clock.with { $0 = Self.epoch.addingTimeInterval(2 * 365 * 86_400) }
        let late = try await refusals(rig.mailbox)
        XCTAssertEqual(late, 1)
        XCTAssertEqual(stored().count, 25)
        clock.with { $0 = Self.epoch }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(stored().count, 25)
    }

    @MainActor
    func testNarrowingTheRangeOnAnIdleFolderDropsTheRowsOutsideItWithoutRefusal() async throws {
        let rig = try mirrored(.all)
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 30, from: Self.epoch.addingTimeInterval(-90 * 86_400))
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.messages("a", folder: "INBOX").count, 30)
        let events = rig.events.stream
        rig.chosen.with { $0 = .days30 }
        await rig.mailbox.rangeChanged("a")
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").isEmpty)
        rig.events.emit(.syncFinished("end"))
        var failed = false
        for await event in events {
            if event == .syncFinished("end") { break }
            if case .syncFailed = event { failed = true }
        }
        XCTAssertFalse(failed)
    }

    @MainActor
    func testRemovingAMailboxCancelsItsRunningPassBeforePurging() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 450, from: Self.epoch)
        rig.transport.holds.with { $0 = ["fetchSummaries"] }
        let running = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "INBOX") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        rig.access.emit(.connectorRemoved("a"))
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(rig.mailbox.passes.isEmpty)
        rig.transport.release()
        _ = try await running.value
        try await wait { rig.mailbox.passes.isEmpty }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").isEmpty)
        XCTAssertNil(rig.mailbox.lastSync("a", folder: "INBOX"))
        XCTAssertEqual(rig.transport.chunks.with { $0.count }, 1)
    }

    @MainActor
    func testFailingOlderLoadKeepsTheListAndShowsAToast() async throws {
        let rig = try mirrored()
        rig.fill("INBOX", count: 1_000, from: Self.epoch)
        let state = await started(rig)
        XCTAssertEqual(state.summaries.count, 721)
        XCTAssertEqual(state.listTail, .older)
        rig.transport.failure.with { $0 = MailFailure.timeout }
        await state.loadTail()
        XCTAssertEqual(state.summaries.count, 721)
        XCTAssertEqual(state.toast?.kind, .olderFailed)
        XCTAssertEqual(state.listState, .loaded)
        rig.transport.failure.with { $0 = nil }
        await state.loadTail()
        XCTAssertEqual(state.summaries.count, 1_000)
        XCTAssertNil(state.listTail)
    }

    @MainActor
    func testOpeningOfflineShowsOneReadToastWithRetryAndRetryLoadsTheBody() async throws {
        let rig = try mirrored()
        rig.fill("INBOX", count: 3, from: Self.epoch, flags: [])
        let state = await started(rig)
        let id = "1:0:INBOX"
        rig.transport.failure.with { $0 = MailFailure.timeout }
        await state.open(id)
        XCTAssertEqual(state.toast?.kind, .readFailed)
        XCTAssertEqual(state.toast?.retries, true)
        XCTAssertFalse(state.summary(id)?.flags.contains(.seen) ?? true)
        rig.transport.failure.with { $0 = nil }
        await state.retryToast()
        XCTAssertNil(state.toast)
        XCTAssertEqual(state.card(id)?.content, .text("plain text"))
        XCTAssertEqual(state.card(id)?.bodyFailed, false)
    }

    @MainActor
    func testSearchPagesPerFolderSkipsFailingFoldersAndKeepsScopesApart() async throws {
        let rig = try Rig()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 150, from: Self.epoch, subject: "Offer")
        rig.fill("Archive", count: 20, from: Self.epoch.addingTimeInterval(-500_000), subject: "Offer")
        rig.fill("Trash", count: 5, from: Self.epoch, subject: "Offer")
        let all = try await rig.mailbox.search("a", folder: "INBOX", query: "offer", scope: .all, continuation: nil)
        XCTAssertEqual(all.messages.count, 120)
        XCTAssertFalse(all.messages.contains { $0.folderIDs.contains("Trash") })
        XCTAssertEqual(all.messages.map(\.id), MirrorEngine.sorted(all.messages).map(\.id))
        XCTAssertEqual(all.continuation, SearchContinuation(tokens: ["INBOX": "100"]))
        let rest = try await rig.mailbox.search("a", folder: "INBOX", query: "offer", scope: .all, continuation: all.continuation)
        XCTAssertEqual(rest.messages.count, 50)
        XCTAssertNil(rest.continuation)
        let here = try await rig.mailbox.search("a", folder: "Archive", query: "offer", scope: .here, continuation: all.continuation)
        XCTAssertEqual(here.messages.count, 20)
        XCTAssertNil(here.continuation)
        let hereFirst = try await rig.mailbox.search("a", folder: "INBOX", query: "offer", scope: .here, continuation: nil)
        XCTAssertEqual(hereFirst.continuation, SearchContinuation(tokens: ["INBOX": "100"]))
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").isEmpty)
        rig.transport.failingFolders.with { $0 = ["Archive"] }
        let partial = try await rig.mailbox.search("a", folder: "INBOX", query: "offer", scope: .all, continuation: nil)
        XCTAssertEqual(partial.skipped, ["Archive"])
        XCTAssertEqual(partial.messages.count, 100)
        rig.transport.failingFolders.with { $0 = ["Archive", "INBOX"] }
        do {
            _ = try await rig.mailbox.search("a", folder: "INBOX", query: "offer", scope: .all, continuation: nil)
            XCTFail("must throw")
        } catch {
            guard case .provider = error else { return XCTFail() }
        }
    }

    func testIMAPListsIdsNewestFirstSinceADateAndKnowsOfOlderMail() async throws {
        let seen = Locked<[String]>([])
        let stream = scriptedServer { tag, line in
            seen.with { $0.append(line) }
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"] }
            if line.contains("BEFORE") { return ["* SEARCH 1 2", "\(tag) OK done"] }
            if line.contains("SEARCH") { return ["* SEARCH 5 6 7", "\(tag) OK done"] }
            return nil
        }
        let client = imapClient(stream)
        XCTAssertEqual(client.ranges, MailboxRange.allCases)
        let listing = try await client.listIDs(folderID: "INBOX", since: Self.epoch, limit: nil)
        XCTAssertEqual(listing.ids, ["7:7:INBOX", "7:6:INBOX", "7:5:INBOX"])
        XCTAssertTrue(listing.hasOlder)
        let wire = seen.with { $0.joined(separator: "\n") }
        XCTAssertTrue(wire.contains("UID SEARCH UNDELETED SINCE 14-Jan-2027"))
        XCTAssertTrue(wire.contains("UID SEARCH UNDELETED BEFORE 14-Jan-2027"))
        let limited = try await client.listIDs(folderID: "INBOX", since: nil, limit: 2)
        XCTAssertEqual(limited.ids, ["7:7:INBOX", "7:6:INBOX"])
        XCTAssertTrue(limited.hasOlder)
        let everything = try await client.listIDs(folderID: "INBOX", since: nil, limit: nil)
        XCTAssertEqual(everything.ids.count, 3)
        XCTAssertFalse(everything.hasOlder)
    }

    func testIMAPFetchesSummariesForGivenIdsAndFlagsForKnownOnes() async throws {
        let seen = Locked<[String]>([])
        let envelope = "ENVELOPE (\"Wed, 17 Jul 1996 02:23:25 -0700 (PDT)\" \"IMAP4rev1 WG mtg\" ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((NIL NIL \"imap\" \"cac.washington.edu\")) NIL NIL NIL \"<B27397@cac.washington.edu>\")"
        let stream = scriptedServer { tag, line in
            seen.with { $0.append(line) }
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"] }
            if line.contains("FETCH") && line.contains("ENVELOPE") {
                return ["* 1 FETCH (UID 5 FLAGS (\\Seen) INTERNALDATE \"17-Jul-1996 02:44:25 -0700\" RFC822.SIZE 4286 \(envelope) BODYSTRUCTURE (\"TEXT\" \"PLAIN\" (\"CHARSET\" \"US-ASCII\") NIL NIL \"7BIT\" 10 1))",
                        "\(tag) OK done"]
            }
            if line.contains("FETCH") {
                return ["* 1 FETCH (UID 5 FLAGS (\\Seen \\Flagged))", "* 2 FETCH (UID 6 FLAGS ())", "\(tag) OK done"]
            }
            return nil
        }
        let client = imapClient(stream)
        let found = try await client.fetchSummaries(folderID: "INBOX", ids: ["7:5:INBOX", "7:6:INBOX", "8:9:INBOX"])
        XCTAssertEqual(found.map(\.id), ["7:5:INBOX"])
        XCTAssertEqual(found.first?.subject, "IMAP4rev1 WG mtg")
        let refreshed = try await client.refreshFlags(folderID: "INBOX", known: ["7:5:INBOX", "7:6:INBOX", "7:9:INBOX", "8:1:INBOX"],
                                                      cursor: "ignored")
        XCTAssertEqual(refreshed.flags, ["7:5:INBOX": [.seen, .flagged], "7:6:INBOX": []])
        XCTAssertNil(refreshed.cursor)
        let wire = seen.with { $0.joined(separator: "\n") }
        XCTAssertTrue(wire.contains("UID FETCH 5:6 (UID FLAGS INTERNALDATE"))
        XCTAssertTrue(wire.contains("UID FETCH 5:6,9 (UID FLAGS)"))
    }

    @MainActor
    func testBogusDatesNeverBecomeTheReachOrANegativeCutoff() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 800, from: Self.epoch)
        let bogus = MessageSummary(id: "1:bogus:INBOX", threadID: "b", subject: "Bogus", from: "A",
                                   receivedAt: Date(timeIntervalSince1970: -5_000), flags: [.seen], folderIDs: ["INBOX"])
        rig.transport.corpus.with { $0["INBOX", default: []].append(bogus) }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        try await rig.mailbox.loadOlder("a", folder: "INBOX")
        XCTAssertTrue(rig.mailbox.messages("a", folder: "INBOX").contains { $0.id == "1:bogus:INBOX" })
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let since = try XCTUnwrap(rig.transport.listings.with { $0.last?.since })
        XCTAssertGreaterThanOrEqual(since, MailboxRange.earliest)
        XCTAssertEqual(since, Self.epoch.addingTimeInterval(-799 * 3_600))
        XCTAssertEqual(MirrorEngine.cutoff(.days30, reach: Date(timeIntervalSince1970: -5_000), now: Self.epoch), MailboxRange.earliest)
    }

    @MainActor
    func testFlagsAreRefreshedForEveryKnownMessageNotJustTheNewest() async throws {
        let rig = try mirrored(.year)
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 2_500, from: Self.epoch, flags: [.seen])
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 0)
        rig.transport.serverFlags.with { $0["1:2499:INBOX"] = [] }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 1)
        XCTAssertEqual(rig.transport.knowns.with { $0.last?.count }, 2_500)
    }

    @MainActor
    func testTheHistoryCursorIsReadBeforeTheFirstPassListsAnythingAndCoversFetchedMail() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 5, from: Self.epoch)
        rig.transport.startValue.with { $0 = "s7" }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let order = rig.transport.calls.with { $0.filter { ["startCursor", "listIDs", "fetchSummaries", "refreshFlags"].contains($0) } }
        XCTAssertEqual(order, ["startCursor", "listIDs", "fetchSummaries", "refreshFlags"])
        XCTAssertEqual(rig.transport.cursors.with { $0 }, ["s7"])
        XCTAssertEqual(rig.transport.knowns.with { $0.first?.count }, 5)
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.transport.cursors.with { $0 }, ["s7", "c1"])
        XCTAssertEqual(rig.transport.calls.with { $0.filter { $0 == "startCursor" }.count }, 2)
    }

    @MainActor
    func testTheServerUnseenCountReplacesTheRangeCountAndFollowsLocalReads() async throws {
        let rig = try mirrored()
        try await rig.mailbox.refreshFolders("a")
        rig.fill("INBOX", count: 3, from: Self.epoch, flags: [])
        rig.transport.counts.with { $0["INBOX"] = FolderCount(unseen: 9, total: 40) }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 9)
        XCTAssertEqual(rig.mailbox.unseenCount("a", folder: "INBOX"), 9)
        let id = try XCTUnwrap(rig.mailbox.messages("a", folder: "INBOX").first?.id)
        try await rig.mailbox.setFlags("a", messageID: id, add: [.seen], remove: [])
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 8)
        rig.transport.counts.with { $0["INBOX"] = nil }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        XCTAssertEqual(rig.mailbox.unreadCount("a"), 8)
        rig.transport.counts.with { $0 = [:] }
        XCTAssertNil(rig.mailbox.unseenCount("a", folder: "Nowhere"))
    }

    @MainActor
    func testDraftsBadgeFollowsSavingDeletingAndSendingAtOnceAndKeepsTheMirroredTotal() async throws {
        let rig = try mirrored()
        rig.transport.folderList.with {
            $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Drafts", name: "Drafts", role: .drafts)]
        }
        try await rig.mailbox.refreshFolders("a")
        rig.fill("Drafts", count: 9, from: Self.epoch)
        try await rig.mailbox.refresh("a", folder: "Drafts")
        let state = await started(rig)
        func badge() -> Int? { state.folderRows.first { $0.folder.role == .drafts }?.count }
        XCTAssertEqual(badge(), 9)
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "Neu" }
        await state.save(id)
        XCTAssertEqual(badge(), 10)
        state.edit(id) { $0.subject = "Neu 2" }
        await state.save(id)
        XCTAssertEqual(badge(), 10)
        await state.deleteDraft(id)
        XCTAssertEqual(badge(), 9)
        let opened = await state.editDraft("1:0:Drafts")
        let mirroredID = try XCTUnwrap(opened)
        XCTAssertEqual(badge(), 9)
        rig.transport.failure.with { $0 = MailFailure.timeout }
        await state.deleteDraft(mirroredID)
        XCTAssertNotNil(state.draft(mirroredID))
        XCTAssertEqual(badge(), 9)
        rig.transport.failure.with { $0 = nil }
        await state.deleteDraft(mirroredID)
        XCTAssertEqual(badge(), 8)
        rig.fill("Drafts", count: 8, from: Self.epoch)
        rig.transport.corpus.with { $0["Drafts"]?.removeAll { $0.id == "1:0:Drafts" } }
        try await rig.mailbox.refresh("a", folder: "Drafts")
        state.refreshCounts()
        XCTAssertEqual(badge(), 7)
        XCTAssertTrue(state.goneDrafts["a"]?.isEmpty ?? true)
    }

    @MainActor
    private func draftRig(count: Int, separateIDs: Bool) async throws -> (rig: Rig, state: InboxState) {
        let rig = try mirrored()
        rig.transport.folderList.with {
            $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Drafts", name: "Drafts", role: .drafts)]
        }
        rig.transport.separateDraftIDs.with { $0 = separateIDs }
        rig.transport.mirrorsDrafts.with { $0 = true }
        try await rig.mailbox.refreshFolders("a")
        rig.fill("Drafts", count: count, from: Self.epoch)
        try await rig.mailbox.refresh("a", folder: "Drafts")
        return (rig, await started(rig))
    }

    @MainActor
    func testSavingADraftPutsItsRowIntoTheMirrorAndSwapsTheOldOneWithoutAPass() async throws {
        for separate in [false, true] {
            let (rig, state) = try await draftRig(count: 3, separateIDs: separate)
            await state.selectFolder("Drafts")
            let listed = rig.transport.listings.with { $0.count }
            let id = try XCTUnwrap(state.compose())
            state.edit(id) {
                $0.to = "x@y.de"
                $0.subject = "Neu"
                $0.body = "Erster Text"
            }
            await state.save(id)
            let first = try XCTUnwrap(state.draft(id)?.mirrorID)
            let row = try XCTUnwrap(rig.mailbox.messages("a", folder: "Drafts").first { $0.id == first })
            XCTAssertEqual(row.subject, "Neu")
            XCTAssertEqual(row.toRaw, "x@y.de")
            XCTAssertEqual(row.snippet, "Erster Text")
            XCTAssertEqual(row.receivedAt, Self.epoch)
            XCTAssertTrue(row.flags.contains(.draft))
            state.edit(id) {
                $0.to = nil
                $0.bcc = "h@x.de"
                $0.subject = "Neu 2"
            }
            await state.save(id)
            let second = try XCTUnwrap(state.draft(id)?.mirrorID)
            XCTAssertNotEqual(first, second)
            let rows = rig.mailbox.messages("a", folder: "Drafts")
            XCTAssertEqual(rows.count, 4)
            XCTAssertFalse(rows.contains { $0.id == first })
            XCTAssertEqual(rows.first { $0.id == second }?.bccRaw, "h@x.de")
            try await wait { state.rows.contains { $0.id == second } }
            XCTAssertEqual(state.rows.count, 4)
            XCTAssertFalse(state.rows.contains { $0.id == first })
            XCTAssertEqual(rig.transport.listings.with { $0.count }, listed)
            let shown = state.rowWindow(limit: Int.max).items.first { $0.id == second }
            XCTAssertEqual(shown?.sender, "h@x.de")
            XCTAssertEqual(shown?.subject, "Neu 2")
        }
    }

    @MainActor
    func testADraftSavedWhileAMirrorPassRunsSurvivesThatPass() async throws {
        let (rig, state) = try await draftRig(count: 3, separateIDs: false)
        rig.transport.mirrorsDrafts.with { $0 = false }
        rig.transport.holds.with { $0 = ["listIDs"] }
        let pass = Task { @MainActor in try await rig.mailbox.refresh("a", folder: "Drafts") }
        try await wait { rig.transport.waiting.with { $0.count } == 1 }
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.subject = "Neu" }
        await state.save(id)
        let saved = try XCTUnwrap(state.draft(id)?.mirrorID)
        rig.transport.release()
        try await pass.value
        XCTAssertTrue(rig.mailbox.draftIDs("a").contains(saved))
        XCTAssertEqual(rig.mailbox.draftIDs("a").count, 4)
    }

    @MainActor
    func testTheMirrorKeepsTheBccHeaderOfAMessage() throws {
        let envelope = "* 5 FETCH (UID 5 FLAGS (\\Draft) ENVELOPE (NIL \"Nur Bcc\" ((NIL NIL \"me\" \"x.test\")) ((NIL NIL \"me\" \"x.test\")) ((NIL NIL \"me\" \"x.test\")) NIL NIL ((\"Hans\" NIL \"h\" \"x.test\")) NIL \"<d@x.test>\"))"
        let summary = IMAPSMTPClient.summary(try fetched(envelope), uid: 5, folder: "Drafts", uidValidity: 1)
        XCTAssertEqual(summary.bccRaw, "Hans <h@x.test>")
        XCTAssertEqual(summary.toRaw, "")
        XCTAssertEqual(InboxState.recipients(InboxState.addressed(summary, card: nil)), "Hans")
        let kept = Draft(to: nil, bcc: "Hans <h@x.test>", subject: "s", body: "b")
        XCTAssertEqual(MirrorEngine.draftRow("d", kept, folder: "Drafts", account: "me@x.test", thread: "", at: Self.epoch).bccRaw,
                       "Hans <h@x.test>")
    }

    @MainActor
    func testUnsavedOutboxIsCountedAndSavedAgain() async throws {
        let rig = try mirrored()
        let state = await started(rig)
        XCTAssertEqual(state.outboxUnsaved, 0)
        try rig.database.write { try $0.execute(sql: "ALTER TABLE mail_outbox RENAME TO mail_outbox_away") }
        rig.transport.failure.with { $0 = MailFailure.connectionClosed }
        guard case .queued = await rig.outbox.send("a", Draft(to: "x@y.de", subject: "s", body: "b")) else { return XCTFail() }
        XCTAssertEqual(state.outboxUnsaved, 1)
        state.resaveOutbox()
        XCTAssertEqual(state.outboxUnsaved, 1)
        try rig.database.write { try $0.execute(sql: "ALTER TABLE mail_outbox_away RENAME TO mail_outbox") }
        state.resaveOutbox()
        XCTAssertEqual(state.outboxUnsaved, 0)
        let saved = try rig.database.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM mail_outbox") }
        XCTAssertEqual(saved, 1)
    }

    @MainActor
    func testFailedMovesPostTheirOwnKindAndRetryFinishesThem() async throws {
        let rig = try mirrored()
        rig.transport.folderList.with {
            $0 = [Folder(id: "INBOX", name: "INBOX", role: .inbox), Folder(id: "Archive", name: "Archive", role: .archive),
                  Folder(id: "Trash", name: "Trash", role: .trash), Folder(id: "Spam", name: "Spam", role: .spam),
                  Folder(id: "Work", name: "Work", role: .other)]
        }
        rig.fill("INBOX", count: 6, from: Self.epoch, flags: [.seen])
        let state = await started(rig)
        let cases: [(ToastKind, (String) async -> Void)] = [
            (.archiveFailed, { await state.archive($0) }),
            (.deleteFailed, { await state.trash($0) }),
            (.moveFailed, { await state.markSpam($0) }),
            (.moveFailed, { await state.move($0, to: "Work") })
        ]
        for (index, entry) in cases.enumerated() {
            let id = "1:\(index):INBOX"
            rig.transport.failure.with { $0 = MailFailure.timeout }
            await entry.1(id)
            XCTAssertEqual(state.toast?.kind, entry.0)
            XCTAssertEqual(state.toast?.retries, true)
            XCTAssertTrue(state.summaries.contains { $0.id == id })
            rig.transport.failure.with { $0 = nil }
            await state.retryToast()
            XCTAssertFalse(state.summaries.contains { $0.id == id })
        }
    }

    func testIMAPReadsASearchReplyLargerThanOneMebibyte() async throws {
        let uids = Array(1...190_000)
        let reply = "* SEARCH " + uids.map(String.init).joined(separator: " ")
        XCTAssertGreaterThan(reply.utf8.count, 1_048_576)
        let stream = scriptedServer { tag, line in
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"] }
            if line.contains("SEARCH") { return [reply, "\(tag) OK done"] }
            return nil
        }
        let listing = try await imapClient(stream).listIDs(folderID: "INBOX", since: nil, limit: 3)
        XCTAssertEqual(listing.ids, ["7:190000:INBOX", "7:189999:INBOX", "7:189998:INBOX"])
        XCTAssertTrue(listing.hasOlder)
    }

    func testIMAPSearchFallsBackWithoutCharsetWhenTheServerRefusesIt() async throws {
        let seen = Locked<[String]>([])
        let envelope = "ENVELOPE (\"Wed, 17 Jul 1996 02:23:25 -0700 (PDT)\" \"Kaese\" ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((\"Terry Gray\" NIL \"gray\" \"cac.washington.edu\")) ((NIL NIL \"imap\" \"cac.washington.edu\")) NIL NIL NIL \"<B1@cac.washington.edu>\")"
        let stream = scriptedServer { tag, line in
            seen.with { $0.append(line) }
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY 7] ok", "\(tag) OK done"] }
            if line.contains("SEARCH"), line.contains("CHARSET") { return ["\(tag) NO [BADCHARSET (US-ASCII)] charset not supported"] }
            if line.contains("SEARCH") { return line.hasSuffix("}") ? ["+ go", "* SEARCH 5 6"] : ["* SEARCH 5 6", "\(tag) OK done"] }
            if line.contains("FETCH") {
                return ["* 1 FETCH (UID 5 FLAGS (\\Seen) INTERNALDATE \"17-Jul-1996 02:44:25 -0700\" RFC822.SIZE 1 \(envelope) BODYSTRUCTURE (\"TEXT\" \"PLAIN\" (\"CHARSET\" \"US-ASCII\") NIL NIL \"7BIT\" 10 1))",
                        "\(tag) OK done"]
            }
            return nil
        }
        let page = try await imapClient(stream).listMessages(folderID: "INBOX", query: "K\u{E4}se", pageToken: nil, maxResults: 10)
        XCTAssertEqual(page.total, 2)
        XCTAssertFalse(page.messages.isEmpty)
        let searches = seen.with { $0.filter { $0.contains("SEARCH") } }
        XCTAssertEqual(searches.count, 2)
        XCTAssertTrue(searches[0].contains("CHARSET UTF-8"))
        XCTAssertFalse(searches[1].contains("CHARSET"))
    }

    @MainActor
    func testUIDValidityChangeEndToEndOverTheScriptedIMAPServer() async throws {
        let validity = Locked(7)
        let uids = Locked<[Int]>(Array(1...25))
        let envelope = { @Sendable (uid: Int) in
            "ENVELOPE (\"Fri, 15 Jan 2027 08:00:00 +0000\" \"S\(uid)\" ((\"A\" NIL \"a\" \"x.test\")) ((\"A\" NIL \"a\" \"x.test\")) ((\"A\" NIL \"a\" \"x.test\")) ((NIL NIL \"me\" \"x.test\")) NIL NIL NIL \"<m\(uid)@x.test>\")"
        }
        let stream = scriptedServer { tag, line in
            if line.contains("LIST") { return ["* LIST (\\HasNoChildren) \"/\" \"INBOX\"", "\(tag) OK done"] }
            if line.contains("EXAMINE") { return ["* OK [UIDVALIDITY \(validity.with { $0 })] ok", "\(tag) OK done"] }
            if line.contains("SEARCH") {
                if line.contains("BEFORE") { return ["* SEARCH", "\(tag) OK done"] }
                return ["* SEARCH " + uids.with { $0 }.map(String.init).joined(separator: " "), "\(tag) OK done"]
            }
            if line.contains("FETCH") {
                let listed = uids.with { $0 }
                if line.contains("ENVELOPE") {
                    return listed.enumerated().map { index, uid in
                        "* \(index + 1) FETCH (UID \(uid) FLAGS (\\Seen) INTERNALDATE \"15-Jan-2027 08:00:00 +0000\" RFC822.SIZE 1 \(envelope(uid)) BODYSTRUCTURE (\"TEXT\" \"PLAIN\" (\"CHARSET\" \"US-ASCII\") NIL NIL \"7BIT\" 10 1))"
                    } + ["\(tag) OK done"]
                }
                return listed.enumerated().map { "* \($0.offset + 1) FETCH (UID \($0.element) FLAGS (\\Seen))" } + ["\(tag) OK done"]
            }
            return nil
        }
        let rig = try Rig(range: .days30, now: { MailTests.epoch })
        rig.access.transport = imapClient(stream)
        try await rig.mailbox.refreshFolders("a")
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let first = Set(rig.mailbox.messages("a", folder: "INBOX").map(\.id))
        XCTAssertEqual(first.count, 25)
        XCTAssertTrue(first.allSatisfy { $0.hasPrefix("7:") })
        validity.with { $0 = 8 }
        try await rig.mailbox.refresh("a", folder: "INBOX")
        let second = Set(rig.mailbox.messages("a", folder: "INBOX").map(\.id))
        XCTAssertEqual(second.count, 25)
        XCTAssertTrue(second.allSatisfy { $0.hasPrefix("8:") })
        validity.with { $0 = 9 }
        uids.with { $0 = [] }
        let events = rig.events.stream
        try await rig.mailbox.refresh("a", folder: "INBOX")
        rig.events.emit(.syncFinished("end"))
        var refused = 0
        for await event in events {
            if event == .syncFinished("end") { break }
            if event == .refused("a", folder: "INBOX") { refused += 1 }
        }
        XCTAssertEqual(refused, 1)
        XCTAssertEqual(Set(rig.mailbox.messages("a", folder: "INBOX").map(\.id)), second)
    }

    private func imapClient(_ stream: ScriptedStream) -> IMAPSMTPClient {
        let settings = ServerSettings(host: "h", port: 993, security: .ssl, username: "u")
        let account = Account(id: "a", displayName: "Me", address: "me@example.com", incoming: settings, outgoing: settings)
        return IMAPSMTPClient(account: account, password: { "s" }, opener: { _, _, _ in stream })
    }
}

extension MailTests {
    static func config(incoming: String, outgoing: String, user: String = "%EMAILADDRESS%") -> String {
        """
        <clientConfig version="1.1"><emailProvider id="x">
        <incomingServer type="pop3"><hostname>pop.x</hostname><port>995</port><socketType>SSL</socketType>
        <username>\(user)</username><authentication>password-cleartext</authentication></incomingServer>
        <incomingServer type="imap"><hostname>\(incoming)</hostname><port>993</port><socketType>plain</socketType>
        <username>\(user)</username><authentication>password-cleartext</authentication></incomingServer>
        <incomingServer type="imap"><hostname>\(incoming)</hostname><port>993</port><socketType>SSL</socketType>
        <username>\(user)</username><authentication>OAuth2</authentication><authentication>password-cleartext</authentication></incomingServer>
        <outgoingServer type="smtp"><hostname>\(outgoing)</hostname><port>587</port><socketType>STARTTLS</socketType>
        <username>\(user)</username><authentication>password-cleartext</authentication></outgoingServer>
        </emailProvider></clientConfig>
        """
    }

    func testAutoconfigTakesFirstSecureIMAPAndSMTPWithPassword() {
        let found = AutoconfigEngine.servers(Data(Self.config(incoming: "imap.%EMAILDOMAIN%", outgoing: "smtp.x").utf8),
                                             address: "anna@beispiel.de")
        XCTAssertEqual(found?.incoming, ServerTemplate(host: "imap.beispiel.de", port: 993, security: .ssl))
        XCTAssertEqual(found?.outgoing, ServerTemplate(host: "smtp.x", port: 587, security: .starttls))
        XCTAssertNil(found?.username)
        let local = AutoconfigEngine.servers(Data(Self.config(incoming: "i.x", outgoing: "s.x", user: "%EMAILLOCALPART%").utf8),
                                             address: "anna@beispiel.de")
        XCTAssertEqual(local?.username, "anna")
        XCTAssertEqual(local?.values[ConnectionField.username], "anna")
        XCTAssertNil(AutoconfigEngine.servers(Data("<clientConfig/>".utf8), address: "a@b.de"))
        XCTAssertNil(AutoconfigEngine.servers(Data("kein xml".utf8), address: "a@b.de"))
    }
}

extension MailTests {
    @MainActor
    func testHeldSendCanBeRecalledAndGoesOutAfterTheHold() async throws {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60), sendHold: .milliseconds(300))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.to = "x@y.de"; $0.subject = "s" }
        await state.send(id)
        XCTAssertEqual(state.draft(id)?.state, .sending)
        XCTAssertEqual(state.toast?.kind, .outboxSent)
        XCTAssertEqual(state.toast?.undoable, true)
        XCTAssertFalse(state.stackOrder.contains(.draft(id)))
        XCTAssertEqual(rig.outbox.keptDrafts.count, 1)
        await state.undoToast()
        XCTAssertEqual(state.draft(id)?.state, .edited)
        XCTAssertTrue(state.stackOrder.contains(.draft(id)))
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(state.draft(id)?.state, .edited)
        await state.send(id)
        try await Task.sleep(for: .milliseconds(900))
        XCTAssertEqual(state.draft(id)?.state, .sent)
        XCTAssertTrue(rig.outbox.keptDrafts.isEmpty)
    }

    @MainActor
    func testQuittingSendsAHeldMailAtOnce() async throws {
        let rig = try Rig()
        let state = InboxState(mailbox: rig.mailbox, outbox: rig.outbox, contacts: ContactState(),
                               autosavePause: .seconds(60), autosaveInterval: .seconds(60), sendHold: .seconds(60))
        await state.start()
        let id = try XCTUnwrap(state.compose())
        state.edit(id) { $0.to = "x@y.de"; $0.subject = "s" }
        await state.send(id)
        XCTAssertEqual(state.draft(id)?.state, .sending)
        await state.flushDrafts(within: .seconds(5))
        XCTAssertEqual(state.draft(id)?.state, .sent)
        await state.undoToast()
        XCTAssertEqual(state.draft(id)?.state, .sent)
    }
}

private final class POPServer: @unchecked Sendable {
    let mails = Locked<[(uid: String, raw: String)]>([])
    let deleted = Locked<[String]>([])
    let wire = Locked<[String]>([])

    func stream(offersSTLS: Bool = false) -> ScriptedStream {
        let pending = Locked<[Int]>([])
        return ScriptedStream(greeting: ["+OK ready"]) { [self] line in
            wire.with { $0.append(line) }
            let words = line.split(separator: " ").map(String.init)
            let current = mails.with { $0 }
            switch words.first?.uppercased() ?? "" {
            case "CAPA": return ["+OK", "TOP", "UIDL", "USER", "SASL PLAIN"] + (offersSTLS ? ["STLS"] : []) + ["."]
            case "STLS": return ["+OK begin TLS"]
            case "AUTH": return words.last == Data("\0u@x.de\0pw".utf8).base64EncodedString() ? ["+OK in"] : ["-ERR denied"]
            case "UIDL": return ["+OK"] + current.enumerated().map { "\($0.offset + 1) \($0.element.uid)" } + ["."]
            case "RETR":
                guard let number = Int(words[1]), number <= current.count else { return ["-ERR no"] }
                let lines = current[number - 1].raw.components(separatedBy: "\r\n").map { $0.hasPrefix(".") ? "." + $0 : $0 }
                return ["+OK"] + lines + ["."]
            case "DELE":
                if let number = Int(words[1]) { pending.with { $0.append(number) } }
                return ["+OK"]
            case "QUIT":
                let numbers = pending.with { $0 }
                let gone = numbers.compactMap { current.indices.contains($0 - 1) ? current[$0 - 1].uid : nil }
                deleted.with { $0 += gone }
                mails.with { list in list.removeAll { gone.contains($0.uid) } }
                return ["+OK bye"]
            default: return ["-ERR unknown"]
            }
        }
    }
}

extension MailTests {
    static let outlookShaped = [
        "From: =?UTF-8?Q?J=C3=BCrgen_M=C3=BCller?= <j@x.de>", "To: Anna <a@y.de>, b@y.de",
        "Subject: =?UTF-8?B?UHLDvGZ1bmc=?=", "Date: Thu, 29 Oct 2026 10:00:00 +0100", "Message-ID: <m1@x.de>",
        "MIME-Version: 1.0", "Content-Type: multipart/mixed; boundary=\"outer\"", "",
        "preamble", "--outer", "Content-Type: multipart/related; boundary=rel", "",
        "--rel", "Content-Type: multipart/alternative; boundary=\"alt\"", "",
        "--alt", "Content-Type: text/plain; charset=utf-8", "Content-Transfer-Encoding: quoted-printable", "",
        "Gr=C3=BC=C3=9Fe aus K=C3=B6ln", "--alt", "Content-Type: text/html; charset=utf-8", "Content-Transfer-Encoding: base64", "",
        Data("<p>Grüße <img src=\"cid:pic1\"></p>".utf8).base64EncodedString(), "--alt--", "",
        "--rel", "Content-Type: image/png", "Content-ID: <pic1>", "Content-Transfer-Encoding: base64", "Content-Disposition: inline", "",
        Data([137, 80, 78, 71]).base64EncodedString(), "--rel--",
        "--outer", "Content-Type: application/pdf; name=\"x.pdf\"", "Content-Transfer-Encoding: base64",
        "Content-Disposition: attachment; filename*=UTF-8''R%C3%A9sum%C3%A9.pdf", "",
        Data("PDFDATA".utf8).base64EncodedString(), "--outer--", ""
    ].joined(separator: "\r\n")

    func testRawMessageReadsAForeignMultipartLikeIMAP() {
        let parsed = RawMessageEngine.parse(Data(Self.outlookShaped.utf8))
        let body = RawMessageEngine.body(parsed)
        XCTAssertEqual(body.text, "Grüße aus Köln")
        XCTAssertEqual(body.html, "<p>Grüße <img src=\"cid:pic1\"></p>")
        XCTAssertEqual(body.inlineImages["pic1"], "data:image/png;base64," + Data([137, 80, 78, 71]).base64EncodedString())
        XCTAssertEqual(body.attachments, [AttachmentInfo(id: "2", filename: "Résumé.pdf", mimeType: "application/pdf",
                                                         sizeBytes: Data("PDFDATA".utf8).base64EncodedString().utf8.count)])
        XCTAssertEqual(parsed.data(parsed.root.attachments[0]), Data("PDFDATA".utf8))
        XCTAssertEqual(parsed.root.leaves.map(\.section), ["1.1.1", "1.1.2", "1.2", "2"])
        let summary = RawMessageEngine.summary(parsed, id: "u1", folder: "INBOX", flags: [], received: nil)
        XCTAssertEqual(summary.subject, "Prüfung")
        XCTAssertEqual(summary.from, "Jürgen Müller")
        XCTAssertEqual(summary.toRaw, "Anna <a@y.de>, b@y.de")
        XCTAssertEqual(summary.snippet, "Grüße aus Köln")
        XCTAssertEqual(summary.attachmentCount, 1)
        XCTAssertEqual(summary.receivedAt, DateEngine.parseMessageDate("Thu, 29 Oct 2026 10:00:00 +0100"))
        let plain = RawMessageEngine.parse(Data("Subject: s\n\nnur Text\n".utf8))
        XCTAssertEqual(plain.root.section, "1")
        XCTAssertEqual(RawMessageEngine.body(plain).text, "nur Text\n")
    }

    func testInlineFilesCountAsAttachmentsAndHTMLOnlyMailHasAPreview() throws {
        let apple = [
            "Subject: Plan", "Content-Type: multipart/mixed; boundary=m", "",
            "--m", "Content-Type: text/plain; charset=utf-8", "", "Anbei der Plan",
            "--m", "Content-Type: application/pdf; name=plan.pdf", "Content-Disposition: inline; filename=plan.pdf",
            "Content-Transfer-Encoding: base64", "", Data("PDF".utf8).base64EncodedString(),
            "--m", "Content-Type: image/jpeg; name=foto.jpg", "Content-ID: <foto1>", "Content-Disposition: inline; filename=foto.jpg",
            "Content-Transfer-Encoding: base64", "", Data([1, 2]).base64EncodedString(), "--m--", ""
        ].joined(separator: "\r\n")
        let parsed = RawMessageEngine.parse(Data(apple.utf8))
        XCTAssertEqual(RawMessageEngine.body(parsed).text, "Anbei der Plan")
        XCTAssertEqual(RawMessageEngine.body(parsed).attachments.map(\.filename), ["plan.pdf", "foto.jpg"])
        XCTAssertEqual(RawMessageEngine.summary(parsed, id: "u", folder: "INBOX", flags: [], received: nil).attachmentCount, 2)
        let unreferenced = Self.outlookShaped.replacingOccurrences(of: Data("<p>Grüße <img src=\"cid:pic1\"></p>".utf8).base64EncodedString(),
                                                                   with: Data("<p>Grüße</p>".utf8).base64EncodedString())
        let shown = RawMessageEngine.parse(Data(unreferenced.utf8))
        XCTAssertEqual(RawMessageEngine.body(shown).attachments.map(\.mimeType), ["image/png", "application/pdf"])
        let structure = try XCTUnwrap(try fetched(
            "* 3 FETCH (BODYSTRUCTURE ((\"TEXT\" \"PLAIN\" (\"CHARSET\" \"utf-8\") NIL NIL \"7BIT\" 20 1 NIL NIL NIL)(\"APPLICATION\" \"PDF\" (\"NAME\" \"a.pdf\") NIL NIL \"BASE64\" 100 NIL (\"INLINE\" (\"FILENAME\" \"a.pdf\")) NIL) \"MIXED\" (\"BOUNDARY\" \"x\") NIL NIL))").structure)
        XCTAssertEqual(structure.attachments.map(\.filename), ["a.pdf"])
        XCTAssertEqual(structure.firstPlainText?.section, "1")
        let letter = RawMessageEngine.parse(Data("Subject: News\r\nContent-Type: text/html; charset=utf-8\r\n\r\n<style>p{}</style><p>Neue Ausgabe</p>".utf8))
        XCTAssertEqual(RawMessageEngine.summary(letter, id: "n", folder: "INBOX", flags: [], received: nil).snippet, "Neue Ausgabe")
        XCTAssertTrue(RawMessageEngine.body(letter).attachments.isEmpty)
    }

    func testATextPartOfTheBodyKindStaysTheBodyAndOnlyASecondNamedOneIsAnAttachment() throws {
        let lone = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: text/plain; charset=utf-8", "Content-Disposition: inline; filename=note.txt", "", "Inhalt"
        ].joined(separator: "\r\n").utf8))
        XCTAssertEqual(RawMessageEngine.body(lone).text, "Inhalt")
        XCTAssertTrue(RawMessageEngine.body(lone).attachments.isEmpty)
        XCTAssertTrue(lone.root.attachments.isEmpty)
        let loneHTML = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: text/html; charset=utf-8", "Content-Disposition: inline; filename=page.html", "", "<p>x</p>"
        ].joined(separator: "\r\n").utf8))
        XCTAssertEqual(RawMessageEngine.body(loneHTML).html, "<p>x</p>")
        XCTAssertTrue(RawMessageEngine.body(loneHTML).attachments.isEmpty)
        let second = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: multipart/mixed; boundary=m", "",
            "--m", "Content-Type: text/plain; charset=utf-8", "", "Haupttext",
            "--m", "Content-Type: text/plain; charset=utf-8", "Content-Disposition: inline; filename=notes.txt", "", "Notizen",
            "--m", "Content-Type: text/plain; charset=utf-8", "", "Weiterer Teil ohne Namen",
            "--m", "Content-Type: text/plain; charset=utf-8", "Content-Disposition: attachment", "", "Anhang",
            "--m--", ""
        ].joined(separator: "\r\n").utf8))
        XCTAssertEqual(RawMessageEngine.body(second).text, "Haupttext")
        XCTAssertEqual(RawMessageEngine.body(second).attachments.map(\.id), ["2", "4"])
        let named = try fetched(
            "* 3 FETCH (BODYSTRUCTURE ((\"TEXT\" \"PLAIN\" (\"CHARSET\" \"utf-8\") NIL NIL \"7BIT\" 20 1 NIL (\"INLINE\" (\"FILENAME\" \"a.txt\")) NIL)(\"TEXT\" \"PLAIN\" (\"CHARSET\" \"utf-8\") NIL NIL \"7BIT\" 20 1 NIL (\"INLINE\" (\"FILENAME\" \"b.txt\")) NIL) \"MIXED\" (\"BOUNDARY\" \"x\") NIL NIL))")
        XCTAssertEqual(named.structure?.firstPlainText?.section, "1")
        XCTAssertEqual(named.structure?.attachments.map(\.filename), ["b.txt"])
    }

    func testAnInlineImageIsHiddenOnlyWhenItWasActuallyEmbeddedAndTheHTMLDrawsIt() throws {
        let structure = try XCTUnwrap(try fetched(
            "* 3 FETCH (BODYSTRUCTURE ((\"TEXT\" \"HTML\" (\"CHARSET\" \"utf-8\") NIL NIL \"7BIT\" 20 1 NIL NIL NIL)(\"IMAGE\" \"PNG\" NIL \"<Pic1>\" NIL \"BASE64\" 100 NIL (\"INLINE\" (\"FILENAME\" \"p.png\")) NIL) \"RELATED\" (\"BOUNDARY\" \"x\") NIL NIL))").structure)
        let html = "<img src=\"cid:pic1\">"
        XCTAssertEqual(structure.inlineContentIDs, ["pic1"])
        XCTAssertTrue(structure.attachments(html: html, embedded: ["pic1"]).isEmpty)
        XCTAssertEqual(structure.attachments(html: html, embedded: []).map(\.filename), ["p.png"])
        XCTAssertEqual(structure.attachments(html: html, embedded: ["other"]).map(\.filename), ["p.png"])
        XCTAssertEqual(structure.attachments(html: "<p>x</p>", embedded: ["pic1"]).map(\.filename), ["p.png"])
        XCTAssertTrue(structure.attachments.isEmpty)
    }

    func testStructuralPartsOfSignedEncryptedAndReportMailsAreNoAttachments() {
        let signed = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: multipart/signed; protocol=\"application/pgp-signature\"; boundary=m", "",
            "--m", "Content-Type: text/plain; charset=utf-8", "", "Text",
            "--m", "Content-Type: application/pgp-signature", "", "SIG", "--m--", ""
        ].joined(separator: "\r\n").utf8))
        XCTAssertTrue(signed.root.attachments.isEmpty)
        let encrypted = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: multipart/encrypted; protocol=\"application/pgp-encrypted\"; boundary=m", "",
            "--m", "Content-Type: application/pgp-encrypted", "", "Version: 1",
            "--m", "Content-Type: application/octet-stream; name=encrypted.asc", "", "DATA", "--m--", ""
        ].joined(separator: "\r\n").utf8))
        XCTAssertEqual(encrypted.root.attachments.map(\.filename), ["encrypted.asc"])
        let report = RawMessageEngine.parse(Data([
            "Subject: s", "Content-Type: multipart/report; report-type=delivery-status; boundary=m", "",
            "--m", "Content-Type: text/plain; charset=utf-8", "", "Zustellung gescheitert",
            "--m", "Content-Type: message/delivery-status", "", "Final-Recipient: rfc822; x@y.de",
            "--m", "Content-Type: text/rfc822-headers", "", "Subject: s", "--m--", ""
        ].joined(separator: "\r\n").utf8))
        XCTAssertTrue(report.root.attachments.isEmpty)
        XCTAssertEqual(RawMessageEngine.summary(report, id: "r", folder: "INBOX", flags: [], received: nil).attachmentCount, 0)
    }

    func testRawMessageReadsBackWhatALFASends() throws {
        let account = Account(id: "a", displayName: "Anna", address: "a@x.de",
                              incoming: ServerSettings(host: "h", port: 0, security: .ssl, username: ""), outgoing: ServerSettings(host: "h", port: 0, security: .ssl, username: ""))
        let draft = Draft(to: "b@y.de", subject: "Grüße", body: "Hallo Welt", attachments: [
            Attachment(filename: "plan.pdf", mimeType: "application/pdf", data: Data(repeating: 7, count: 3_000))
        ], bodyHTML: "<p>Hallo <b>Welt</b></p>")
        let built = try MessageEngine.build(draft, account: account, messageID: "id1")
        let parsed = RawMessageEngine.parse(built.data)
        let body = RawMessageEngine.body(parsed)
        XCTAssertEqual(body.text?.trimmingCharacters(in: .whitespacesAndNewlines), "Hallo Welt")
        XCTAssertEqual(body.html?.trimmingCharacters(in: .whitespacesAndNewlines), "<p>Hallo <b>Welt</b></p>")
        XCTAssertEqual(body.attachments.map(\.filename), ["plan.pdf"])
        XCTAssertEqual(parsed.data(parsed.root.attachments[0]), Data(repeating: 7, count: 3_000))
        XCTAssertEqual(RawMessageEngine.summary(parsed, id: "x", folder: "f", flags: [], received: nil).subject, "Grüße")
    }

    func testPOPSessionLogsInListsAndUndoesDotStuffing() async throws {
        let server = POPServer()
        server.mails.with { $0 = [("a1", "Subject: eins\r\n\r\nx"), ("b2", "Subject: zwei\r\n\r\n.punkt\r\n..zwei")] }
        let settings = ServerSettings(host: "pop", port: 995, security: .ssl, username: "u@x.de")
        let session = try await POPSession.open(settings: settings, opener: { _, _, _ in server.stream() })
        try await session.authenticate(user: "u@x.de", secret: "pw")
        let listed = try await session.identifiers()
        XCTAssertEqual(listed.map(\.uid), ["a1", "b2"])
        let awaited1 = try await session.retrieve(2)
        XCTAssertEqual(String(decoding: awaited1, as: UTF8.self), "Subject: zwei\r\n\r\n.punkt\r\n..zwei\r\n")
        await session.quit()
        let denied = try await POPSession.open(settings: settings, opener: { _, _, _ in server.stream() })
        do {
            try await denied.authenticate(user: "u@x.de", secret: "falsch")
            XCTFail("accepted")
        } catch MailFailure.authenticationRejected {}
        let explicit = ServerSettings(host: "pop", port: 110, security: .starttls, username: "u@x.de")
        do {
            _ = try await POPSession.open(settings: explicit, opener: { _, _, _ in server.stream() })
            XCTFail("opened without STLS")
        } catch MailFailure.tlsUnavailable {}
        _ = try await POPSession.open(settings: explicit, opener: { _, _, _ in server.stream(offersSTLS: true) })
    }

    func testPOPMailboxKeepsMailLocallyAndRemovesServerCopiesByTheSetting() async throws {
        let server = POPServer()
        server.mails.with { $0 = [("a1", Self.outlookShaped), ("b2", "Subject: zwei\r\nFrom: b@y.de\r\n\r\nTag")] }
        let database = try SQLiteStore(path: ":memory:")
        let clock = Locked(Date(timeIntervalSince1970: 1_800_000_000))
        let account = Account(id: "p", displayName: "P", address: "u@x.de",
                              incoming: ServerSettings(host: "pop", port: 995, security: .ssl, username: "u@x.de"),
                              outgoing: ServerSettings(host: "smtp", port: 465, security: .ssl, username: "u@x.de"),
                              incomingProtocol: .pop3)
        let smtp = ScriptedStream(greeting: ["220 ready"]) { line in
            if line.hasPrefix("EHLO") { return ["250-h", "250 AUTH PLAIN"] }
            if line.hasPrefix("AUTH") { return ["235 ok"] }
            if line.hasPrefix("MAIL") || line.hasPrefix("RCPT") { return ["250 ok"] }
            if line == "DATA" { return ["354 go"] }
            if line == "." { return ["250 queued"] }
            if line == "QUIT" { return ["221 bye"] }
            return []
        }
        let pop = POPSMTPClient(account: account, database: database, password: { "pw" },
                                opener: { host, _, _ in host == "smtp" ? smtp : server.stream() }, now: { clock.with { $0 } })
        XCTAssertTrue(pop.inboxOnly)
        let listing = try await pop.listIDs(folderID: POPSMTPClient.inboxID, since: nil, limit: nil)
        XCTAssertEqual(listing.ids, ["b2", "a1"])
        let summaries = try await pop.fetchSummaries(folderID: POPSMTPClient.inboxID, ids: listing.ids)
        XCTAssertEqual(summaries.map(\.subject), ["zwei", "Prüfung"])
        let awaited2 = try await pop.fetchBody(messageID: "a1").text
        XCTAssertEqual(awaited2, "Grüße aus Köln")
        let awaited3 = try await pop.fetchAttachment(messageID: "a1", attachmentID: "2")
        XCTAssertEqual(awaited3, Data("PDFDATA".utf8))
        try await pop.setFlags(messageID: "b2", add: [.seen, .flagged], remove: [])
        let awaited4 = try await pop.refreshFlags(folderID: POPSMTPClient.inboxID, known: ["a1", "b2"], cursor: nil).flags
        XCTAssertEqual(awaited4,
                       ["a1": [], "b2": [.seen, .flagged]])
        try await pop.expire(.keep, now: clock.with { $0 })
        try await pop.trash(messageID: "a1", folderID: nil)
        let awaited5 = try await pop.listIDs(folderID: POPSMTPClient.inboxID, since: nil, limit: nil).ids
        XCTAssertEqual(awaited5, ["b2"])
        let inTrash = try await pop.listIDs(folderID: POPSMTPClient.trashID, since: nil, limit: nil).ids
        XCTAssertEqual(inTrash, ["a1"])
        try await pop.move(messageID: "a1", toFolderID: POPSMTPClient.inboxID)
        let restored = try await pop.listIDs(folderID: POPSMTPClient.inboxID, since: nil, limit: nil).ids
        XCTAssertEqual(restored, ["b2", "a1"])
        try await pop.trash(messageID: "a1", folderID: nil)
        XCTAssertTrue(server.deleted.with { $0 }.isEmpty)
        try await pop.expire(.deleted, now: clock.with { $0 })
        XCTAssertEqual(server.deleted.with { $0 }, ["a1"])
        try await pop.expire(.day, now: clock.with { $0 }.addingTimeInterval(3_600))
        XCTAssertEqual(server.deleted.with { $0 }, ["a1"])
        try await pop.expire(.day, now: clock.with { $0 }.addingTimeInterval(90_000))
        XCTAssertEqual(server.deleted.with { $0 }, ["a1", "b2"])
        let awaited6 = try await pop.fetchBody(messageID: "b2").text
        XCTAssertEqual(awaited6, "Tag\r\n")
        let awaited7 = try await pop.listIDs(folderID: POPSMTPClient.inboxID, since: nil, limit: nil).ids
        XCTAssertEqual(awaited7, ["b2"])
        try await pop.send(Draft(to: "c@z.de", subject: "Antwort", body: "ok", messageID: "s1"))
        try await pop.fileSent(Draft(to: "c@z.de", subject: "Antwort", body: "ok", messageID: "s1"), into: nil)
        let awaited8 = try await pop.listIDs(folderID: POPSMTPClient.sentID, since: nil, limit: nil).ids
        XCTAssertEqual(awaited8, ["sent:s1"])
        let wasSent = try await pop.wasSent(messageID: "s1", in: nil)
        XCTAssertTrue(wasSent)
        let saved = try await pop.saveDraft(Draft(to: "d@z.de", subject: "Entwurf", body: "halb", receiptTo: "u@x.de"),
                                            replacing: nil, into: nil)
        let again = try await pop.saveDraft(Draft(to: "d@z.de", subject: "Entwurf 2", body: "fast"), replacing: saved.id, into: nil)
        let awaited9 = try await pop.listIDs(folderID: POPSMTPClient.draftsID, since: nil, limit: nil).ids
        XCTAssertEqual(awaited9, [again.id])
        let stored = try await pop.fetchDraft(messageID: again.id)
        XCTAssertEqual(stored.draft.subject, "Entwurf 2")
        XCTAssertEqual(stored.draft.to, "d@z.de")
        XCTAssertEqual(stored.draft.body.trimmingCharacters(in: .whitespacesAndNewlines), "fast")
        try await pop.deleteDraft(id: again.id)
        let awaited10 = try await pop.listIDs(folderID: POPSMTPClient.draftsID, since: nil, limit: nil).ids.isEmpty
        XCTAssertTrue(awaited10)
        try await pop.trash(messageID: "a1", folderID: nil)
        let emptied = try await pop.listIDs(folderID: POPSMTPClient.trashID, since: nil, limit: nil).ids
        XCTAssertTrue(emptied.isEmpty)
        do {
            try await pop.archive(messageID: "b2", folderID: nil)
            XCTFail("archived")
        } catch MailFailure.unsupportedCapability {}
    }
}

@MainActor
private final class Setting {
    var value = MailStoreSettings(attachments: true)
    var cap: Int?
}

final class AttachmentFileTests: XCTestCase {
    private static let epoch = Date(timeIntervalSince1970: 1_800_000_000)

    private func directory() throws -> URL {
        let base = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true)
        let made = base.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        return made
    }

    func testPathsAreStableDistinctAndSafe() {
        let one = AttachmentFileEngine.relativePath(connector: "a", message: "1:2:INBOX", attachment: "2", filename: "Plan.pdf")
        XCTAssertEqual(one, AttachmentFileEngine.relativePath(connector: "a", message: "1:2:INBOX", attachment: "2", filename: "Plan.pdf"))
        XCTAssertNotEqual(one, AttachmentFileEngine.relativePath(connector: "a", message: "1:2:INBOX", attachment: "3", filename: "Plan.pdf"))
        XCTAssertNotEqual(one, AttachmentFileEngine.relativePath(connector: "b", message: "1:2:INBOX", attachment: "2", filename: "Plan.pdf"))
        XCTAssertTrue(one.hasPrefix(AttachmentFileEngine.connectorDirectory("a") + "/"))
        XCTAssertTrue(one.hasSuffix("/Plan.pdf"))
        XCTAssertEqual(AttachmentFileEngine.safeName("../a/b:c\\d.txt"), "_a_b_c_d.txt")
        XCTAssertEqual(AttachmentFileEngine.safeName("..."), AttachmentFileEngine.fallbackName)
        XCTAssertEqual(AttachmentFileEngine.safeName("   "), AttachmentFileEngine.fallbackName)
        let long = AttachmentFileEngine.safeName(String(repeating: "\u{E4}", count: 200) + ".pdf")
        XCTAssertLessThanOrEqual(long.utf8.count, FileName.nameLimit)
        XCTAssertTrue(long.hasSuffix(".pdf"))
    }

    @MainActor
    private func rig(_ setting: Setting, base: URL) throws -> (store: AttachmentFileStore, database: SQLiteStore) {
        let database = try SQLiteStore(path: ":memory:")
        let store = AttachmentFileStore(database: database, directory: base, now: { Self.epoch }, settings: { setting.value },
                                        cap: { _ in setting.cap },
                                        resolve: { RememberedFolder(url: URL(fileURLWithPath: String(decoding: $0, as: UTF8.self), isDirectory: true)) })
        return (store, database)
    }

    @MainActor
    private func mail(_ database: SQLiteStore, _ id: String, connector: String = "a", day: Int) throws {
        let summary = MessageSummary(id: id, threadID: "t", subject: "S", from: "A", fromRaw: "a@x.de", toRaw: "me@x.de", snippet: "s",
                                     receivedAt: Self.epoch.addingTimeInterval(Double(day) * 86_400), flags: [.seen], folderIDs: ["INBOX"],
                                     attachmentCount: 1, messageIDHeader: "<\(id)>")
        try database.write { db in try MailboxStore.insert(db, connector: connector, folder: "INBOX", summary) }
    }

    @MainActor
    func testStoredBytesAreServedFromDiskAndNothingIsStoredWhileOff() async throws {
        let base = try directory()
        defer { try? FileManager.default.removeItem(at: base) }
        let setting = Setting()
        let (store, _) = try rig(setting, base: base)
        setting.value.attachments = false
        let refused = await store.store(Data([1, 2, 3]), connector: "a", message: "m1", attachment: "2", filename: "a.pdf", receivedAt: Self.epoch)
        XCTAssertFalse(refused)
        XCTAssertTrue(store.files().isEmpty)
        setting.value.attachments = true
        let kept = await store.store(Data([1, 2, 3]), connector: "a", message: "m1", attachment: "2", filename: "a.pdf", receivedAt: Self.epoch)
        XCTAssertTrue(kept)
        let entry = try XCTUnwrap(store.files().first)
        let url = try XCTUnwrap(store.root()).appendingPathComponent(entry.path)
        XCTAssertEqual(try Data(contentsOf: url), Data([1, 2, 3]))
        let served = await store.data("a", message: "m1", attachment: "2")
        XCTAssertEqual(served, Data([1, 2, 3]))
        let missing = await store.data("a", message: "m1", attachment: "9")
        XCTAssertNil(missing)
        try FileManager.default.removeItem(at: url)
        let lost = await store.data("a", message: "m1", attachment: "2")
        XCTAssertNil(lost)
        XCTAssertTrue(store.files().isEmpty)
    }

    @MainActor
    func testTheCapEvictsTheOldestFilesAndKeepsTheMailRows() async throws {
        let base = try directory()
        defer { try? FileManager.default.removeItem(at: base) }
        let setting = Setting()
        setting.cap = 10
        let (store, database) = try rig(setting, base: base)
        for (index, name) in ["m1", "m2", "m3"].enumerated() {
            try mail(database, name, day: index + 1)
            let kept = await store.store(Data(repeating: 7, count: 4), connector: "a", message: name, attachment: "1", filename: "f.bin",
                                         receivedAt: Self.epoch.addingTimeInterval(Double(index + 1) * 86_400))
            XCTAssertTrue(kept)
        }
        XCTAssertEqual(Set(store.files().map(\.message)), ["m2", "m3"])
        let gone = await store.data("a", message: "m1", attachment: "1")
        XCTAssertNil(gone)
        let survivor = await store.data("a", message: "m3", attachment: "1")
        XCTAssertNotNil(survivor)
        let rows = try database.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM mail_message") }
        XCTAssertEqual(rows, 3)
        let older = await store.store(Data(repeating: 7, count: 4), connector: "a", message: "m0", attachment: "1", filename: "f.bin",
                                      receivedAt: Self.epoch)
        XCTAssertFalse(older)
        XCTAssertEqual(Set(store.files().map(\.message)), ["m2", "m3"])
        setting.cap = 4
        store.enforce()
        XCTAssertEqual(store.files().map(\.message), ["m3"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: store.root()?.path ?? "").count, 1)
    }

    @MainActor
    func testFilesGoWhenTheirMailLeavesTheMirrorOrTheAccountIsRemoved() async throws {
        let base = try directory()
        defer { try? FileManager.default.removeItem(at: base) }
        let setting = Setting()
        let (store, database) = try rig(setting, base: base)
        try mail(database, "m1", day: 1)
        try mail(database, "m2", day: 2)
        try mail(database, "o1", connector: "b", day: 1)
        for (connector, name) in [("a", "m1"), ("a", "m2"), ("b", "o1")] {
            let kept = await store.store(Data([1]), connector: connector, message: name, attachment: "1", filename: "f.bin", receivedAt: Self.epoch)
            XCTAssertTrue(kept)
        }
        let root = try XCTUnwrap(store.root())
        let first = try XCTUnwrap(store.files().first { $0.message == "m1" })
        try database.write { db in try db.execute(sql: "DELETE FROM mail_message WHERE inlet = 'a' AND id = 'm1'") }
        store.sweep("a")
        XCTAssertEqual(Set(store.files().map(\.message)), ["m2", "o1"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(first.path).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(first.path).deletingLastPathComponent().path))
        store.removeConnector("a")
        XCTAssertEqual(store.files().map(\.message), ["o1"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(AttachmentFileEngine.connectorDirectory("a")).path))
        let other = await store.data("b", message: "o1", attachment: "1")
        XCTAssertNotNil(other)
        store.removeAll()
        XCTAssertTrue(store.files().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
    }

    @MainActor
    func testMovingTheFolderCarriesTheFilesAndSwitchesTheRoot() async throws {
        let base = try directory()
        let target = try directory()
        defer {
            try? FileManager.default.removeItem(at: base)
            try? FileManager.default.removeItem(at: target)
        }
        let bookmark = Data(target.path.utf8)
        let setting = Setting()
        let (store, _) = try rig(setting, base: base)
        let kept = await store.store(Data([5, 6]), connector: "a", message: "m1", attachment: "1", filename: "f.bin", receivedAt: Self.epoch)
        XCTAssertTrue(kept)
        let before = try XCTUnwrap(store.root())
        let moved = await store.move(to: bookmark) { setting.value.folder = bookmark }
        XCTAssertTrue(moved)
        let after = try XCTUnwrap(store.root())
        XCTAssertNotEqual(before.standardizedFileURL, after.standardizedFileURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: before.path))
        let served = await store.data("a", message: "m1", attachment: "1")
        XCTAssertEqual(served, Data([5, 6]))
        let back = await store.move(to: nil) { setting.value.folder = nil }
        XCTAssertTrue(back)
        XCTAssertEqual(try XCTUnwrap(store.root()).standardizedFileURL, before.standardizedFileURL)
        let again = await store.data("a", message: "m1", attachment: "1")
        XCTAssertEqual(again, Data([5, 6]))
    }

    @MainActor
    func testRememberedFolderRenewsAStaleBookmark() async throws {
        let base = try directory()
        let target = try directory()
        defer {
            try? FileManager.default.removeItem(at: base)
            try? FileManager.default.removeItem(at: target)
        }
        let stale = Data("stale".utf8)
        let fresh = Data(target.path.utf8)
        let setting = Setting()
        setting.value.folder = stale
        var renewed: [Data] = []
        let store = AttachmentFileStore(database: try SQLiteStore(path: ":memory:"), directory: base, now: { Self.epoch }, settings: { setting.value },
                                        cap: { _ in setting.cap },
                                        resolve: { bookmark in
                                            RememberedFolder(url: target, renewed: bookmark == stale ? fresh : nil)
                                        },
                                        renew: { bookmark in
                                            renewed.append(bookmark)
                                            setting.value.folder = bookmark
                                        })
        XCTAssertNotNil(store.root())
        XCTAssertEqual(renewed, [fresh])
        XCTAssertNotNil(store.root())
        let moved = await store.move(to: nil) { setting.value.folder = nil }
        XCTAssertTrue(moved)
        let refused = AttachmentFileStore(database: try SQLiteStore(path: ":memory:"), directory: base, settings: { MailStoreSettings(folder: fresh) },
                                          resolve: { _ in nil })
        XCTAssertNil(refused.root())
    }
}
