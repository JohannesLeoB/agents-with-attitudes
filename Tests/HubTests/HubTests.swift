import Core
import Design
import Foundation
import GRDB
@testable import Storage
import XCTest
@testable import Hub

private extension SQLiteStore {
    static func inMemory() throws -> SQLiteStore {
        try SQLiteStore(path: ":memory:")
    }
}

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

private enum FakeError: Error, Equatable {
    case auth
    case down
    case refused
}

private struct FakeText: Error {
    let text: String
}

private struct StatusFailure: StatusErrorPort {
    let status: Int
}

private struct ReasonedFailure: StatusErrorPort {
    let status: Int
    let reason: String?
}

private struct ShapeFailure: ShapeErrorPort {}

private actor Gate {
    private var open = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if open { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func release() {
        open = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

private actor Ticker {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private(set) var requested: [Duration] = []

    var waiters: Int { waiting.count }

    func sleep(_ duration: Duration) async {
        requested.append(duration)
        await withCheckedContinuation { waiting.append($0) }
    }

    func tick() {
        let current = waiting
        waiting = []
        current.forEach { $0.resume() }
    }
}

private actor Counter {
    private(set) var calls = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var blocking = false

    func block() { blocking = true }

    func run() async {
        calls += 1
        guard blocking else { return }
        blocking = false
        await withCheckedContinuation { gate = $0 }
    }

    func release() {
        gate?.resume()
        gate = nil
    }
}

private protocol PingPort: Sendable {
    var steps: [(done: Int, total: Int)] { get }
    func ping() async throws -> Int
}

private final class FakePing: PingPort, @unchecked Sendable {
    private let state = Locked<(calls: Int, failure: (any Error)?, gate: Gate?)>((0, nil, nil))
    private let reported = Locked<[(done: Int, total: Int)]>([])

    var calls: Int { state.with { $0.calls } }

    var steps: [(done: Int, total: Int)] { reported.with { $0 } }

    func setFailure(_ error: (any Error)?) { state.with { $0.failure = error } }

    func setGate(_ gate: Gate?) { state.with { $0.gate = gate } }

    func ping() async throws -> Int {
        let (gate, failure) = state.with { current -> (Gate?, (any Error)?) in
            current.calls += 1
            return (current.gate, current.failure)
        }
        if let gate { await gate.wait() }
        if let failure { throw failure }
        return 1
    }
}

private struct MeteredPing: PingPort {
    let wrapped: any PingPort
    let meter: CostMeter

    var steps: [(done: Int, total: Int)] { wrapped.steps }

    func ping() async throws -> Int {
        meter.record()
        return try await wrapped.ping()
    }
}

private struct FakeFiles: FilesPort {
    var gate: Gate?

    func projectFolders() async throws -> [FileFolder] {
        if let gate { await gate.wait() }
        return [FileFolder(id: "f1", name: "Project")]
    }
    func drives() async throws -> [FileFolder] { [] }
    func files(in folderID: String) async throws -> [FileEntry] { [] }
    func read(_ fileID: String) async throws -> Data { Data() }
    func put(name: String, mimeType: String, data: Data, into folderID: String) async throws -> FileEntry {
        FileEntry(id: name, name: name, mimeType: mimeType)
    }
}

private final class FakeChanges: ChangePort, @unchecked Sendable {
    private let state = Locked<(opened: Int, ended: Int, live: AsyncThrowingStream<Void, any Error>.Continuation?)>((0, 0, nil))

    var opened: Int { state.with { $0.opened } }
    var ended: Int { state.with { $0.ended } }

    func changes() -> AsyncThrowingStream<Void, any Error> {
        let (stream, continuation) = AsyncThrowingStream<Void, any Error>.makeStream()
        continuation.onTermination = { [state] _ in state.with { $0.ended += 1 } }
        state.with { $0.opened += 1; $0.live = continuation }
        return stream
    }

    func push() { state.with { _ = $0.live?.yield() } }

    func fail(_ error: any Error) { state.with { $0.live }?.finish(throwing: error) }
}

private final class FakeKeychain: KeychainPort, @unchecked Sendable {
    private let entries = Locked<[KeySlot: String]>([:])
    private let failing = Locked(false)
    private let unreadable = Locked(false)
    private let deletesLeft = Locked<Int?>(nil)

    var slots: Set<KeySlot> { entries.with { Set($0.keys) } }

    func setFailing(_ value: Bool) { failing.with { $0 = value } }
    func setUnreadable(_ value: Bool) { unreadable.with { $0 = value } }
    func failDeletes(after count: Int?) { deletesLeft.with { $0 = count } }

    func put(_ value: String, at slot: KeySlot) throws {
        if failing.with({ $0 }) { throw KeychainFailure.status(-25_300) }
        entries.with { $0[slot] = value }
    }

    func get(_ slot: KeySlot) throws -> String? {
        if unreadable.with({ $0 }) { throw KeychainFailure.status(-25_308) }
        return entries.with { $0[slot] }
    }

    func delete(_ slot: KeySlot) throws {
        if let left = deletesLeft.with({ $0 }) {
            if left == 0 {
                entries.with { $0[slot] = nil }
                throw KeychainFailure.status(-25_244)
            }
            deletesLeft.with { $0 = left - 1 }
        }
        entries.with { $0[slot] = nil }
    }
}

private final class HandCadence: CadencePort, @unchecked Sendable {
    private let runner = Locked<SyncPort?>(nil)
    private let planned = Locked<[String: Cadence]>([:])
    private let fired = Locked(0)
    private let continuation: AsyncStream<SyncReport>.Continuation
    let reports: AsyncStream<SyncReport>

    init() {
        (reports, continuation) = AsyncStream<SyncReport>.makeStream()
    }

    var triggers: Int { fired.with { $0 } }

    func planned(_ connector: Connector.ID, _ capability: Capability) -> Cadence? {
        planned.with { $0[connector + "|" + capability.rawValue] }
    }

    func attach(_ runner: @escaping SyncPort) { self.runner.with { $0 = runner } }

    func plan(_ connector: Connector.ID, _ capability: Capability, _ cadence: Cadence) {
        planned.with { $0[connector + "|" + capability.rawValue] = cadence }
    }

    @discardableResult
    func trigger(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport {
        fired.with { $0 += 1 }
        guard let run = runner.with({ $0 }) else { return SyncReport(connector: connector, capability: capability, result: .skipped) }
        let report = await run(connector, capability)
        continuation.yield(report)
        return report
    }
}

private final class FakeCost: CostPort, @unchecked Sendable {
    private let items = Locked<[CostItem]>([])

    var all: [CostItem] { items.with { $0 } }

    var calls: Int { items.with { $0.reduce(0) { $0 + $1.cost.calls } } }

    func book(_ item: CostItem) { items.with { $0.append(item) } }
}

private struct FakeSignIn: SignInPort {
    func signIn(_ connector: Connector, input: [Field.ID: String]) async throws -> Grant {
        Grant(values: ["token": input["address"] ?? connector.id])
    }

    func renew(_ grant: Grant) async throws -> Grant { grant }

    func signOut(_ connector: Connector) async throws {}
}

private struct GivenSignIn: SignInPort {
    let grant: Grant

    func signIn(_ connector: Connector, input: [Field.ID: String]) async throws -> Grant { grant }

    func renew(_ grant: Grant) async throws -> Grant { grant }

    func signOut(_ connector: Connector) async throws {}
}

private final class SwitchedSignIn: SignInPort, Sendable {
    let grant = Locked(Grant(values: [:]))

    func signIn(_ connector: Connector, input: [Field.ID: String]) async throws -> Grant { grant.with { $0 } }

    func renew(_ grant: Grant) async throws -> Grant { grant }

    func signOut(_ connector: Connector) async throws {}
}

private struct RefusingSignIn: SignInPort {
    func signIn(_ connector: Connector, input: [Field.ID: String]) async throws -> Grant { Grant(values: ["token": "t"]) }

    func renew(_ grant: Grant) async throws -> Grant { grant }

    func signOut(_ connector: Connector) async throws {}

    func revoke(_ grant: Grant) async throws { throw URLError(.notConnectedToInternet) }
}

private struct FakeProbe: ProbePort {
    let accepting: Locked<Bool>
    let stalling: Locked<Bool>
    let gate: Locked<Gate?>
    let rejectionKind: Locked<FailureKind?>

    func probe(_ connector: Connector, _ grant: Grant) async throws -> ProbeResult {
        if stalling.with({ $0 }) { try await Task.sleep(for: .seconds(3600)) }
        if let gate = gate.with({ $0 }) { await gate.wait() }
        let account = grant.values["token"] ?? connector.id
        if accepting.with({ $0 }) { return ProbeResult(account: account) }
        return ProbeResult(account: account, rejection: Hint(text: "hint.fake.rejected", kind: rejectionKind.with { $0 }))
    }
}

private final class FakeProvider: ConnectorProviderPort, @unchecked Sendable {
    let id: String
    let capabilities: Set<Capability>
    let form: [Field]
    let presets: [Preset]
    let ping = FakePing()
    let changes = FakeChanges()
    let renewals = Locked<[GrantRenewal]>([])
    let signIn: any SignInPort
    let probe: any ProbePort
    private let accepting = Locked(true)
    private let stalling = Locked(false)
    private let probeGate = Locked<Gate?>(nil)
    private let filesGate = Locked<Gate?>(nil)
    private let rejectionKind = Locked<FailureKind?>(nil)

    init(id: String = "fake", capabilities: Set<Capability>, signIn: (any SignInPort)? = nil, form: [Field] = [], presets: [Preset] = []) {
        self.id = id
        self.capabilities = capabilities
        self.signIn = signIn ?? FakeSignIn()
        self.form = form
        self.presets = presets
        probe = FakeProbe(accepting: accepting, stalling: stalling, gate: probeGate, rejectionKind: rejectionKind)
    }

    func setFilesGate(_ value: Gate?) { filesGate.with { $0 = value } }

    func setAccepting(_ value: Bool) { accepting.with { $0 = value } }

    func setStalling(_ value: Bool) { stalling.with { $0 = value } }

    func classify(_ error: any Error) -> Classification {
        if let text = error as? FakeText {
            return Classification(kind: .transient, original: Original(provider: "fake", text: text.text))
        }
        switch error as? FakeError {
        case .auth: return Classification(kind: .signIn, original: Original(provider: "fake", code: "auth"))
        case .down: return Classification(kind: .transient, original: Original(provider: "fake", code: "down"))
        case .refused: return Classification(kind: .rejected, original: Original(provider: "fake", code: "refused"))
        case nil: return Classification.generic(error)
        }
    }

    func adapter<P>(_ port: P.Type, for connector: Connector, _ grant: Grant, renewal: GrantRenewal) throws -> P {
        renewals.with { $0.append(renewal) }
        let made: Any
        switch ObjectIdentifier(port) {
        case ObjectIdentifier((any PingPort).self): made = ping as any PingPort
        case ObjectIdentifier((any FilesPort).self): made = FakeFiles(gate: filesGate.with { $0 }) as any FilesPort
        case ObjectIdentifier((any ChangePort).self): made = changes as any ChangePort
        default: throw HubFailure.capabilityMissing(connector.id, connector.capabilities.first ?? .mail)
        }
        guard let typed = made as? P else { throw HubFailure.capabilityMissing(connector.id, .mail) }
        return typed
    }
}

private func registry() -> PortRegistry {
    var registry = PortRegistry()
    registry.register(
        (any PingPort).self,
        capability: .mail,
        wrap: { MeteredPing(wrapped: $0, meter: $1) },
        sync: { port, connector, reporter in
            for step in port.steps { reporter(done: step.done, total: step.total) }
            let value = try await port.ping()
            return SyncOutcome(deliveries: [.mailboxes: [Mailbox(id: connector + "/" + String(value), connector: connector, name: "Inbox", role: "inbox")]])
        }
    )
    return registry.withFiles()
}

@MainActor
private struct Rig {
    static let socket = Socket(
        id: "fake.mail", provider: "fake", title: "Mail", capabilities: [.mail], owner: .person("p1"),
        way: .form([Field(id: "address", title: "address", holdsAccount: true)]))

    static let filesSocket = Socket(
        id: "fake.files", provider: "fake", title: "Files", capabilities: [.mail, .files], owner: .person("p1"),
        way: .form([Field(id: "address", title: "address", holdsAccount: true)]))

    let connections: Connections
    let provider: FakeProvider
    let keychain: FakeKeychain
    let cadence: HandCadence
    let cost: FakeCost
    let database: SQLiteStore

    static func make(
        capabilities: Set<Capability> = [.mail], sockets: [Socket] = [Rig.socket],
        database: SQLiteStore? = nil, provider: FakeProvider? = nil, keychain: FakeKeychain? = nil,
        cadences: [Capability: Cadence] = [:], deadlines: Deadlines = .standard, reportLimit: Int = 100,
        providers: [any ConnectorProviderPort]? = nil
    ) throws -> Rig {
        let provider = provider ?? FakeProvider(capabilities: capabilities)
        let keychain = keychain ?? FakeKeychain()
        let cadence = HandCadence()
        let cost = FakeCost()
        let database = try database ?? SQLiteStore.inMemory()
        let configuration = Configuration(
            person: Person(id: "p1", name: "P"), company: CompanySetup(sockets: sockets),
            providers: providers ?? [provider], keychain: keychain, cadence: cadence, cost: cost, catalog: registry(),
            deadlines: deadlines, reportLimit: reportLimit, cadences: cadences)
        return Rig(connections: try Connections.make(configuration, database: database), provider: provider,
                   keychain: keychain, cadence: cadence, cost: cost, database: database)
    }

    func connect(_ address: String, socket: Socket = Rig.socket) async throws -> Connector {
        try await connections.setup.add(socket, input: .fields(["address": address]))
    }
}

private struct StubCheck: ConnectionCheckPort {
    let catalogID: String
    let body: @Sendable (KeyValues) async throws -> String?

    func check(_ values: KeyValues) async throws -> String? { try await body(values) }
}

private func emptyTemplates() -> TemplateStore {
    TemplateStore(directory: HubTests.scratch("templates-"))
}

@MainActor
private func until(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<400 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}

final class HubTests: XCTestCase {
    @MainActor
    func testAcceptedProbeConnectsAndPortsFollowCapabilities() async throws {
        let rig = try Rig.make()
        let connector = try await rig.connect("a@x")
        guard case .connected = connector.state else { return XCTFail("state \(connector.state)") }
        XCTAssertEqual(rig.connections.setup.connectors.map(\.id), [connector.id])
        let ping = try rig.connections.access.port((any PingPort).self, for: connector.id)
        let value = try await ping.ping()
        XCTAssertEqual(value, 1)
        XCTAssertEqual(rig.cost.calls, 1)
        XCTAssertThrowsError(try rig.connections.access.port((any FilesPort).self, for: connector.id)) {
            XCTAssertEqual($0 as? HubFailure, .capabilityMissing(connector.id, .files))
        }
        XCTAssertThrowsError(try rig.connections.access.port((any ChangePort).self, for: connector.id)) {
            XCTAssertEqual($0 as? HubFailure, .provider(Hint(text: "hub.hint.port.unknown", detail: String(describing: (any ChangePort).self))))
        }
        XCTAssertThrowsError(try rig.connections.access.port((any PingPort).self, for: "nobody")) {
            XCTAssertEqual($0 as? HubFailure, .notConnected("nobody"))
        }
    }

    @MainActor
    func testTwoSocketsOfOneProviderCarryTheirOwnCapabilitiesAndTheLargerWidensTheSameAddress() async throws {
        let mailOnly = Socket(
            id: "fake.gmail", provider: "fake", title: "Gmail", capabilities: [.mail], owner: .person("p1"),
            way: .form([Field(id: "address", title: "address", holdsAccount: true)]))
        let full = Socket(
            id: "fake.google", provider: "fake", title: "Google", capabilities: [.mail, .calendar, .contacts, .files],
            owner: .person("p1"), way: .form([Field(id: "address", title: "address", holdsAccount: true)]))
        let provider = FakeProvider(capabilities: [.mail, .calendar, .contacts, .files])
        let rig = try Rig.make(sockets: [mailOnly, full], provider: provider)
        let small = try await rig.connect("a@x.test", socket: mailOnly)
        let large = try await rig.connect("b@x.test", socket: full)
        XCTAssertEqual(small.capabilities, [.mail])
        XCTAssertEqual(large.capabilities, [.mail, .calendar, .contacts, .files])
        let widened = try await rig.connect("a@x.test", socket: full)
        XCTAssertEqual(widened.id, small.id)
        XCTAssertEqual(widened.capabilities, [.mail, .calendar, .contacts, .files])
        XCTAssertEqual(widened.title, "Google")
        XCTAssertEqual(rig.connections.setup.connectors.count, 2)
        do {
            _ = try await rig.connect("a@x.test", socket: mailOnly)
            XCTFail("add must throw")
        } catch {
            XCTAssertEqual(error as? SetupFailure, .duplicate)
        }
    }

    @MainActor
    func testTheSameAddressIsRefusedAcrossProvidersAndCases() async throws {
        let first = FakeProvider(capabilities: [.mail])
        let other = FakeProvider(id: "other", capabilities: [.mail])
        let otherSocket = Socket(
            id: "other.mail", provider: "other", title: "Other", capabilities: [.mail], owner: .person("p1"),
            way: .form([Field(id: "address", title: "address", holdsAccount: true)]))
        let rig = try Rig.make(sockets: [Rig.socket, otherSocket], provider: first, providers: [first, other])
        _ = try await rig.connect("Anna@X.test")
        for (address, socket) in [("anna@x.test", Rig.socket), ("ANNA@x.test", otherSocket), (" anna@x.test ", otherSocket)] {
            do {
                _ = try await rig.connect(address, socket: socket)
                XCTFail("add must throw")
            } catch {
                XCTAssertEqual(error as? SetupFailure, .duplicate)
            }
        }
        XCTAssertEqual(rig.connections.setup.connectors.count, 1)
        _ = try await rig.connect("berta@x.test", socket: otherSocket)
        XCTAssertEqual(rig.connections.setup.connectors.count, 2)
    }

    @MainActor
    func testAFailedAccountIsNeverRenewedThroughAnotherProvider() async throws {
        let first = FakeProvider(capabilities: [.mail])
        let other = FakeProvider(id: "other", capabilities: [.mail])
        let otherSocket = Socket(
            id: "other.mail", provider: "other", title: "Other", capabilities: [.mail], owner: .person("p1"),
            way: .form([Field(id: "address", title: "address", holdsAccount: true)]))
        let rig = try Rig.make(sockets: [Rig.socket, otherSocket], provider: first, providers: [first, other])
        let connector = try await rig.connect("a@x")
        first.setAccepting(false)
        _ = try? await rig.connections.setup.probe(connector.id)
        XCTAssertTrue(rig.connections.setup.connectors[0].state.canRenew)
        do {
            _ = try await rig.connect("a@x", socket: otherSocket)
            XCTFail("add must throw")
        } catch {
            XCTAssertEqual(error as? SetupFailure, .duplicate)
        }
        XCTAssertEqual(rig.connections.setup.connectors.map(\.provider), ["fake"])
    }

    @MainActor
    func testRenewalRefusesAnotherAddressAndKeepsTheFailedConnector() async throws {
        let rig = try Rig.make()
        let first = try await rig.connect("a@x")
        rig.provider.setAccepting(false)
        _ = try? await rig.connections.setup.probe(first.id)
        rig.provider.setAccepting(true)
        let renewal = try XCTUnwrap(rig.connections.setup.renewal(of: first.id))
        XCTAssertEqual(renewal.values[Input.expectedAccountKey], "a@x")
        var wrong = renewal.values
        wrong["address"] = "b@x"
        do {
            _ = try await rig.connections.setup.add(renewal.socket, input: .fields(wrong))
            XCTFail("add must throw")
        } catch {
            XCTAssertEqual(error, .probeFailed(Hint(text: HintEngine.accountMismatchText, detail: "a@x")))
        }
        XCTAssertEqual(rig.connections.setup.connectors.map(\.id), [first.id])
        XCTAssertTrue(rig.connections.setup.connectors[0].state.canRenew)
        var right = renewal.values
        right["address"] = "A@X"
        let renewed = try await rig.connections.setup.add(renewal.socket, input: .fields(right))
        XCTAssertEqual(renewed.id, first.id)
    }

    @MainActor
    func testRemoveKeepsTheKeysOfTheOtherConnector() async throws {
        let rig = try Rig.make()
        let a = try await rig.connect("a@x")
        let b = try await rig.connect("b@x")
        XCTAssertEqual(Set(rig.keychain.slots.map(\.connector)), [a.id, b.id])
        let settings = try SettingsState(settings: SettingStore(database: rig.database), templates: emptyTemplates())
        settings.setDisplay(.domain, for: a.id)
        settings.setDisplay(.localPart, for: b.id)
        try await rig.connections.setup.remove(a.id)
        settings.forget(a.id)
        let after = try SettingsState(settings: SettingStore(database: rig.database), templates: emptyTemplates())
        XCTAssertEqual(after.display(a.id), .ownName)
        XCTAssertEqual(after.display(b.id), .localPart)
        XCTAssertEqual(rig.keychain.slots.map(\.connector), [b.id])
        XCTAssertEqual(rig.connections.setup.connectors.map(\.id), [b.id])
        _ = try rig.connections.access.port((any PingPort).self, for: b.id)
    }

    @MainActor
    func testRemoveIsAllOrNothing() async throws {
        let grant = Grant(values: ["a": "1", "b": "2"])
        let rig = try Rig.make(provider: FakeProvider(capabilities: [.mail], signIn: GivenSignIn(grant: grant)))
        let connector = try await rig.connect("a@x")
        XCTAssertEqual(rig.keychain.slots.count, 2)
        rig.keychain.failDeletes(after: 1)
        var failed = false
        do { try await rig.connections.setup.remove(connector.id) } catch { failed = true }
        XCTAssertTrue(failed)
        XCTAssertEqual(rig.keychain.slots.count, 2)
        XCTAssertEqual(try rig.keychain.get(KeySlot(connector: connector.id, name: "a")), "1")
        XCTAssertEqual(try rig.keychain.get(KeySlot(connector: connector.id, name: "b")), "2")
        XCTAssertEqual(rig.connections.setup.connectors.map(\.id), [connector.id])
        XCTAssertNotEqual(rig.cadence.planned(connector.id, .mail), .off)
        rig.keychain.failDeletes(after: nil)
        try await rig.connections.setup.remove(connector.id)
        XCTAssertEqual(rig.keychain.slots.count, 0)
        XCTAssertEqual(rig.connections.setup.connectors, [])
    }

    @MainActor
    func testRemoveWorksWhenTheKeysCannotBeRead() async throws {
        let rig = try Rig.make()
        let connector = try await rig.connect("a@x")
        rig.keychain.setUnreadable(true)
        try await rig.connections.setup.remove(connector.id)
        XCTAssertEqual(rig.connections.setup.connectors, [])
        rig.keychain.setUnreadable(false)
        XCTAssertEqual(rig.keychain.slots.count, 0)
    }

    @MainActor
    func testRemoveTurnsTheCadenceOffAndForgetsTheConnectorSettings() async throws {
        let rig = try Rig.make()
        let a = try await rig.connect("a@x")
        rig.connections.rules.setCadence(a.id, .mail, .every(.seconds(60)))
        XCTAssertNotEqual(rig.cadence.planned(a.id, .mail), .off)
        let settings = SettingStore(database: rig.database)
        let sibling = SettingsKey.mailboxDisplay(a.id + "x")
        try settings.store(MailboxDisplay.domain.rawValue, forKey: SettingsKey.mailboxDisplay(a.id))
        try settings.store(MailboxDisplay.domain.rawValue, forKey: sibling)
        try await rig.connections.setup.remove(a.id)
        try SettingsState(settings: settings, templates: emptyTemplates()).forget(a.id)
        XCTAssertEqual(rig.cadence.planned(a.id, .mail), .off)
        XCTAssertEqual(rig.connections.rules.cadence(a.id, .mail), .manual)
        let remaining = try rig.database.read { db in try String.fetchAll(db, sql: "SELECT key FROM setting WHERE instr(key, ?) > 0", arguments: [a.id]) }
        XCTAssertEqual(remaining, [sibling])
    }

    @MainActor
    func testConnectorsOfAMissingProviderSurviveARestart() async throws {
        let database = try SQLiteStore.inMemory()
        let keychain = FakeKeychain()
        let first = try Rig.make(database: database, keychain: keychain)
        let connected = try await first.connect("a@x")
        let failedOne = try await first.connect("b@x")
        first.provider.setAccepting(false)
        _ = try? await first.connections.setup.probe(failedOne.id)
        let restarted = try Rig.make(sockets: [], database: database, keychain: keychain, providers: [])
        XCTAssertEqual(restarted.connections.setup.connectors.count, 2)
        XCTAssertTrue(restarted.connections.setup.connectors.first { $0.id == failedOne.id }?.state.canRenew == true)
        XCTAssertThrowsError(try restarted.connections.access.port((any PingPort).self, for: connected.id))
        XCTAssertEqual(restarted.connections.access.configured(for: .mail).count, 2)
        XCTAssertEqual(restarted.connections.access.connectors(for: .mail).count, 1)
        let again = try Rig.make(database: database, keychain: keychain)
        guard case .connected(let probed)? = again.connections.setup.connectors.first(where: { $0.id == connected.id })?.state else {
            return XCTFail("connected inlet must stay connected across a restart")
        }
        XCTAssertNotEqual(probed, .distantPast)
        try await Task.sleep(for: .milliseconds(5))
        _ = try await again.connections.setup.probe(connected.id)
        guard case .connected(let reprobed)? = again.connections.setup.connectors.first(where: { $0.id == connected.id })?.state else {
            return XCTFail("probe keeps the inlet connected")
        }
        XCTAssertGreaterThan(reprobed, probed)
        let third = try Rig.make(database: database, keychain: keychain)
        guard case .connected(let stored)? = third.connections.setup.connectors.first(where: { $0.id == connected.id })?.state else {
            return XCTFail("reprobed inlet must stay connected")
        }
        XCTAssertEqual(stored.timeIntervalSince1970, reprobed.timeIntervalSince1970, accuracy: 0.001)
    }

    @MainActor
    func testCorruptRowsDoNotStopTheHub() async throws {
        let database = try SQLiteStore.inMemory()
        let keychain = FakeKeychain()
        let first = try Rig.make(database: database, keychain: keychain)
        let good = try await first.connect("a@x")
        try database.write { db in
            try db.execute(sql: "INSERT INTO inlet (id, json) VALUES ('broken', ?)", arguments: [Data("garbage".utf8)])
            try db.execute(sql: "INSERT INTO key_slot (inlet, name) VALUES ('broken', 'token')")
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('cadence|x|mail', ?)", arguments: [Data("garbage".utf8)])
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('lastsync|x|mail', ?)", arguments: [Data("x".utf8)])
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('other', ?)", arguments: [Data("x".utf8)])
            try db.execute(sql: "INSERT INTO inlet_report (inlet, at, json) VALUES ('x', 1, ?)", arguments: [Data("garbage".utf8)])
        }
        let again = try Rig.make(database: database, provider: first.provider, keychain: keychain)
        XCTAssertEqual(again.connections.setup.connectors.map(\.id), [good.id])
        XCTAssertEqual(try ConnectorStore(database: database).slots(of: "broken"), ["token"])
        XCTAssertEqual(again.connections.rules.cadence("x", .mail), .manual)
        XCTAssertEqual(again.connections.setup.report(for: "x"), [])
    }

    @MainActor
    func testWorkingAndConnectingAreNeverStored() async throws {
        let database = try SQLiteStore.inMemory()
        let keychain = FakeKeychain()
        let rig = try Rig.make(database: database, keychain: keychain)
        let connector = try await rig.connect("a@x")
        let gate = Gate()
        rig.provider.ping.setGate(gate)
        let running = Task { @MainActor in _ = await rig.cadence.trigger(connector.id, .mail) }
        let started = await until { rig.provider.ping.calls == 1 }
        XCTAssertTrue(started)
        XCTAssertEqual(rig.connections.setup.connectors[0].state, .working)
        rig.connections.rules.setCadence(connector.id, .mail, .manual)
        let stored = try ConnectorStore(database: database).load()
        XCTAssertNotEqual(stored[0].state, .working)
        XCTAssertTrue(stored[0].state.isConnected)
        await gate.release()
        await running.value
        try database.write { db in
            var legacy = connector
            legacy.state = .working
            try db.execute(sql: "UPDATE inlet SET json = ? WHERE id = ?", arguments: [try JSONEncoder().encode(legacy), connector.id])
        }
        let old = try Rig.make(database: database, provider: rig.provider, keychain: keychain)
        XCTAssertNotEqual(old.connections.setup.connectors[0].state, .working)
        XCTAssertTrue(old.connections.setup.connectors[0].state.isConnected)
        let reading = ConnectorReadEngine.read(
            ConnectorInfo(id: "fake", access: .password, companyOwned: false, fields: [], supplies: [], extras: [],
                            listsAccounts: true, providers: ["fake"], logo: nil),
            setup: old.connections.setup, rules: old.connections.rules)
        XCTAssertNil(reading.note)
        XCTAssertEqual(SettingEngine.durable(.working), .connected(probed: .distantPast))
        XCTAssertEqual(SettingEngine.durable(.connecting), .created)
    }

    @MainActor
    func testFailedConnectorIsRenewedInPlace() async throws {
        let rig = try Rig.make()
        let first = try await rig.connect("a@x")
        rig.provider.setAccepting(false)
        do {
            _ = try await rig.connections.setup.probe(first.id)
            XCTFail("probe must throw")
        } catch SetupFailure.probeFailed {
        }
        XCTAssertTrue(rig.connections.setup.connectors[0].state.canRenew)
        let renewal = try XCTUnwrap(rig.connections.setup.renewal(of: first.id))
        XCTAssertEqual(renewal.socket, Rig.socket)
        XCTAssertEqual(renewal.values, ["address": "a@x", Input.expectedAccountKey: "a@x", Input.renewsKey: first.id])
        rig.provider.setAccepting(true)
        let renewed = try await rig.connect("a@x")
        XCTAssertEqual(renewed.id, first.id)
        XCTAssertEqual(rig.connections.setup.connectors.map(\.id), [first.id])
        guard case .connected(let probed) = rig.connections.setup.connectors[0].state else { return XCTFail("state") }
        XCTAssertGreaterThan(probed, .distantPast)
        XCTAssertEqual(rig.keychain.slots.map(\.connector), [first.id])
        XCTAssertEqual(rig.connections.setup.renewal(of: first.id)?.socket, Rig.socket)
        _ = try rig.connections.access.port((any PingPort).self, for: first.id)
    }

    @MainActor
    func testRetireKeepsEverythingWhenAProviderRefusesAndRemovesAllOtherwise() async throws {
        let refusing = try Rig.make(provider: FakeProvider(capabilities: [.mail], signIn: RefusingSignIn()))
        let kept = try await refusing.connect("a@x")
        let refused = await SignOutEngine.retire(setup: refusing.connections.setup)
        XCTAssertEqual(refused.map(\.connector), [kept.id])
        XCTAssertEqual(refusing.connections.setup.connectors.map(\.id), [kept.id])
        XCTAssertFalse(refusing.keychain.slots.isEmpty)
        let rig = try Rig.make()
        _ = try await rig.connect("b@x")
        let failed = await SignOutEngine.retire(setup: rig.connections.setup)
        XCTAssertTrue(failed.isEmpty)
        XCTAssertTrue(rig.connections.setup.connectors.isEmpty)
        XCTAssertTrue(rig.keychain.slots.isEmpty)
    }

    @MainActor
    func testRenewalDropsKeySlotsTheNewGrantNoLongerHolds() async throws {
        let signIn = SwitchedSignIn()
        signIn.grant.with { $0 = Grant(values: ["token": "t1", "password": "p1"]) }
        let rig = try Rig.make(provider: FakeProvider(capabilities: [.mail], signIn: signIn))
        let connector = try await rig.connect("a@x")
        XCTAssertEqual(Set(rig.keychain.slots.map(\.name)), ["token", "password"])
        signIn.grant.with { $0 = Grant(values: ["token": "t2"]) }
        _ = try await rig.connections.setup.add(Rig.socket, input: .fields(["address": "a@x", Input.renewsKey: connector.id]))
        XCTAssertEqual(Set(rig.keychain.slots.map(\.name)), ["token"])
    }

    @MainActor
    func testUnknownProviderAndKeychainWriteFailureAreReported() async throws {
        let rig = try Rig.make()
        let stranger = Socket(id: "x", provider: "none", title: "X", capabilities: [.mail], owner: .person("p1"), way: .signIn)
        do {
            _ = try await rig.connections.setup.add(stranger, input: .none)
            XCTFail("add must throw")
        } catch {
            XCTAssertEqual(error, .probeFailed(Hint(text: "hub.hint.provider.unknown", detail: "none")))
        }
        rig.keychain.setFailing(true)
        do {
            _ = try await rig.connect("a@x")
            XCTFail("add must throw")
        } catch {
            XCTAssertEqual(error as? SetupFailure, .keychain(-25_300))
        }
        XCTAssertEqual(rig.connections.setup.connectors, [])
        XCTAssertTrue(rig.keychain.slots.isEmpty)
    }

    @MainActor
    func testSyncFailuresMoveTheConnectorState() async throws {
        let rig = try Rig.make()
        let connector = try await rig.connect("a@x")
        rig.provider.ping.setFailure(FakeError.down)
        await rig.cadence.trigger(connector.id, .mail)
        XCTAssertTrue(rig.connections.setup.connectors[0].state.isConnected)
        rig.provider.ping.setFailure(nil)
        await rig.cadence.trigger(connector.id, .mail)
        rig.provider.ping.setFailure(FakeError.auth)
        await rig.cadence.trigger(connector.id, .mail)
        guard case .failed(let hint) = rig.connections.setup.connectors[0].state else { return XCTFail("state") }
        XCTAssertEqual(hint.text, Hint.signInExpiredText)
        XCTAssertEqual(hint.original?.code, "auth")
        XCTAssertEqual(hint.fixIn, .connector(connector.id))
        XCTAssertEqual(rig.connections.access.connectors(for: .mail), [])
        XCTAssertEqual(rig.connections.access.configured(for: .mail).map(\.id), [connector.id])
    }

    @MainActor
    func testReportKeepsTheOriginalAcrossARestart() async throws {
        let database = try SQLiteStore.inMemory()
        let keychain = FakeKeychain()
        let rig = try Rig.make(database: database, keychain: keychain)
        let connector = try await rig.connect("a@x")
        rig.provider.ping.setFailure(FakeText(text: "try later"))
        await rig.cadence.trigger(connector.id, .mail)
        let again = try Rig.make(database: database, provider: rig.provider, keychain: keychain)
        let entry = try XCTUnwrap(again.connections.setup.report(for: connector.id).first)
        XCTAssertEqual(entry.event, .sync)
        XCTAssertEqual(entry.capability, .mail)
        XCTAssertFalse(entry.ok)
        XCTAssertEqual(entry.kind, .transient)
        XCTAssertEqual(entry.original?.text, "try later")
        XCTAssertTrue(again.connections.setup.connectors[0].state.isConnected)
    }

    @MainActor
    func testProbeDeadlineKeepsAConnectedConnectorConnected() async throws {
        let rig = try Rig.make(deadlines: Deadlines(signIn: .seconds(5), probe: .milliseconds(150)))
        let connector = try await rig.connect("a@x")
        rig.provider.setStalling(true)
        do {
            _ = try await rig.connections.setup.probe(connector.id)
            XCTFail("probe must throw")
        } catch {
            guard case .probeFailed(let hint) = error else { return XCTFail("error \(error)") }
            XCTAssertEqual(hint.text, "hub.hint.probe.timeout")
            XCTAssertEqual(hint.kind, .transient)
        }
        XCTAssertTrue(rig.connections.setup.connectors[0].state.isConnected)
    }

    @MainActor
    func testEventsAnnounceChangesSyncsAndRemoval() async throws {
        let rig = try Rig.make()
        var events: [ConnectorEvent] = []
        let stream = rig.connections.access.events
        let collector = Task { @MainActor in for await event in stream { events.append(event) } }
        let connector = try await rig.connect("a@x")
        await rig.cadence.trigger(connector.id, .mail)
        try await rig.connections.setup.remove(connector.id)
        let seen = await until { events.contains(.connectorRemoved(connector.id)) }
        XCTAssertTrue(seen)
        collector.cancel()
        XCTAssertTrue(events.contains(.connectorChanged(connector.id)))
        XCTAssertTrue(events.contains(.syncFinished(.mail, connector.id)))
        XCTAssertTrue(events.contains(.itemsArrived(.mailboxes)))
    }

    @MainActor
    func testALostKeychainMarksTheConnectorAndTheStateIsKept() async throws {
        let database = try SQLiteStore.inMemory()
        let keychain = FakeKeychain()
        let first = try Rig.make(database: database, keychain: keychain)
        let connector = try await first.connect("a@x")
        let lost = try Rig.make(database: database, provider: first.provider, keychain: FakeKeychain())
        XCTAssertTrue(lost.connections.setup.connectors[0].state.isConnected)
        XCTAssertThrowsError(try lost.connections.access.port((any PingPort).self, for: connector.id)) {
            XCTAssertEqual($0 as? HubFailure, .notConnected(connector.id))
        }
        XCTAssertEqual(lost.connections.setup.connectors[0].state, .keychainUnreadable)
        XCTAssertTrue(lost.connections.setup.connectors[0].state.canRenew)
        let back = try Rig.make(database: database, provider: first.provider, keychain: keychain)
        XCTAssertTrue(back.connections.setup.connectors[0].state.isConnected)
        do {
            _ = try await lost.connections.setup.probe(connector.id)
            XCTFail("probe must throw")
        } catch {
            XCTAssertEqual(error, .probeFailed(Hint(text: "hub.hint.keychain.unreadable", fixIn: .connector(connector.id))))
        }
        do {
            _ = try await lost.connections.setup.probe("nobody")
            XCTFail("probe must throw")
        } catch {
            XCTAssertEqual(error, .probeFailed(Hint(text: "hub.hint.connector.unknown", detail: "nobody")))
        }
    }

    @MainActor
    func testChangesTriggerTheSyncAndStopWithTheCadenceOrTheConnector() async throws {
        let rig = try Rig.make(deadlines: Deadlines(watchPause: .milliseconds(10)))
        let connector = try await rig.connect("a@x")
        let provider = rig.provider
        let cadence = rig.cadence
        func wait(_ condition: @escaping @MainActor () -> Bool) async {
            let reached = await until(condition)
            XCTAssertTrue(reached)
        }
        rig.connections.rules.setCadence(connector.id, .mail, .push)
        await wait { provider.changes.opened == 1 }
        provider.changes.push()
        await wait { cadence.triggers == 1 }
        rig.connections.rules.setCadence(connector.id, .mail, .manual)
        await wait { provider.changes.ended == 1 }
        rig.connections.rules.setCadence(connector.id, .mail, .push)
        await wait { provider.changes.opened == 2 }
        provider.changes.fail(URLError(.timedOut))
        await wait { provider.changes.opened == 3 }
        provider.changes.fail(FakeError.refused)
        await wait { provider.changes.ended == 3 }
        await wait { cadence.planned(connector.id, .mail) == .every(Deadlines.standard.pushFallback) }
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(provider.changes.opened, 3)
        rig.connections.rules.setCadence(connector.id, .mail, .every(.seconds(60)))
        await wait { provider.changes.opened == 4 }
        XCTAssertEqual(cadence.planned(connector.id, .mail), .every(.seconds(60)))
        rig.connections.rules.setCadence(connector.id, .mail, .push)
        await wait { provider.changes.opened == 5 }
        try await rig.connections.setup.remove(connector.id)
        await wait { provider.changes.ended == 5 }
    }

    @MainActor
    func testRenewedGrantIsStoredAndAFailedRenewalExpiresTheConnector() async throws {
        let rig = try Rig.make()
        let connector = try await rig.connect("a@x")
        _ = try rig.connections.access.port((any PingPort).self, for: connector.id)
        let renewal = try XCTUnwrap(rig.provider.renewals.with { $0.last })
        renewal.renewed(Grant(values: ["token": "fresh"]))
        let stored = await until { (try? rig.keychain.get(KeySlot(connector: connector.id, name: "token"))) == "fresh" }
        XCTAssertTrue(stored)
        XCTAssertTrue(rig.connections.setup.report(for: connector.id).contains { $0.event == .renewal && $0.ok })
        renewal.failed(FakeError.auth)
        let expired = await until { rig.connections.setup.connectors[0].state.canRenew }
        XCTAssertTrue(expired)
        guard case .failed(let hint) = rig.connections.setup.connectors[0].state else { return XCTFail("state") }
        XCTAssertEqual(hint.text, Hint.signInExpiredText)
        XCTAssertEqual(hint.original?.code, "auth")
        XCTAssertThrowsError(try rig.connections.access.port((any PingPort).self, for: connector.id)) {
            XCTAssertEqual($0 as? HubFailure, .notConnected(connector.id))
        }
    }

    func testRenewalEnginePicksTheSocketByTitleAndFillsTheAccountField() {
        let one = Socket(id: "a", provider: "fake", title: "One", capabilities: [.mail], owner: .company, way: .signIn)
        let two = Socket(id: "b", provider: "fake", title: "Two", capabilities: [.mail], owner: .company,
                        way: .form([Field(id: "user", title: "user", holdsAccount: true), Field(id: "host", title: "host")]),
                        preset: Preset(id: "p", title: "Two", values: ["host": "h"]))
        let failed = Connector(id: "i", provider: "fake", capabilities: [.mail], owner: .company, title: "Two", account: "me@x",
                           state: .failed(Hint(text: "x")))
        let fine = Connector(id: "j", provider: "fake", capabilities: [.mail], owner: .company, title: "Two", account: "me@x")
        XCTAssertEqual(RenewalEngine.renewal(of: "i", connectors: [failed], sockets: [one, two]),
                       Renewal(socket: two, values: ["host": "h", "user": "me@x", Input.expectedAccountKey: "me@x", Input.renewsKey: "i"]))
        XCTAssertEqual(RenewalEngine.renewal(of: "i", connectors: [Connector(id: "i", provider: "fake", capabilities: [.mail], owner: .company,
                                                                       title: "Else", account: "q", state: .keychainUnreadable)],
                                            sockets: [one, two])?.socket, one)
        XCTAssertEqual(RenewalEngine.renewal(of: "j", connectors: [fine], sockets: [one, two])?.socket, two)
        XCTAssertNil(RenewalEngine.renewal(of: "i", connectors: [failed], sockets: []))
        XCTAssertNil(RenewalEngine.renewal(of: "zz", connectors: [failed], sockets: [one]))
    }

    func testKeyChecksMapStatusShapeAndFieldFailures() async throws {
        func provider(_ body: @escaping @Sendable (KeyValues) async throws -> String?) throws -> KeyAccess {
            try XCTUnwrap(KeyAccess.all(checks: [StubCheck(catalogID: "clickup", body: body)], catalog: ConnectorCatalogStore.standard).first)
        }
        let connector = Connector(id: "i", provider: "clickup", capabilities: [], owner: .company, title: "t", account: "old")
        let grant = Grant(values: ["token": "abc"])
        let named = try await provider { $0["token"] == "abc" ? "alice" : nil }.probe.probe(connector, grant)
        XCTAssertEqual(named, ProbeResult(account: "alice"))
        let unnamed = try await provider { _ in nil }.probe.probe(connector, grant)
        XCTAssertEqual(unnamed.account, "clickup")
        let missing = try await provider { _ in "x" }.probe.probe(connector, Grant(values: [:]))
        XCTAssertEqual(missing.rejection, Hint(text: "hub.hint.key.fields.invalid", fixIn: .connector("i")))
        let denied = try await provider { _ in throw StatusFailure(status: 401) }.probe.probe(connector, grant)
        XCTAssertEqual(denied.rejection?.text, "hub.hint.key.rejected")
        XCTAssertEqual(denied.rejection?.kind, .signIn)
        XCTAssertEqual(denied.rejection?.original?.status, 401)
        let absent = try await provider { _ in throw StatusFailure(status: 404) }.probe.probe(connector, grant)
        XCTAssertEqual(absent.rejection?.text, "hub.hint.key.failed")
        XCTAssertEqual(absent.rejection?.kind, .rejected)
        XCTAssertEqual(absent.rejection?.detail, "HTTP 404")
        let told = try await provider { _ in throw ReasonedFailure(status: 400, reason: "credit balance too low") }.probe.probe(connector, grant)
        XCTAssertEqual(told.rejection?.text, "hub.hint.key.failed")
        XCTAssertEqual(told.rejection?.detail, "credit balance too low")
        let shape = try await provider { _ in throw ShapeFailure() }.probe.probe(connector, grant)
        XCTAssertEqual(shape.rejection?.text, "hub.hint.key.failed")
        let field = try await provider { _ in throw KeyFieldFailure(field: "user") }.probe.probe(connector, grant)
        XCTAssertEqual(field.rejection?.detail, "user")
        let busy = try provider { _ in throw StatusFailure(status: 503) }
        do {
            _ = try await busy.probe.probe(connector, grant)
            XCTFail("probe must throw")
        } catch {
            XCTAssertEqual(busy.classify(error).kind, .transient)
            XCTAssertEqual(busy.classify(error).original, Original(provider: "clickup", status: 503))
        }
        do {
            _ = try await provider { _ in throw FakeError.down }.probe.probe(connector, grant)
            XCTFail("probe must throw")
        } catch {
            XCTAssertEqual(error as? FakeError, .down)
        }
        do {
            _ = try await provider { _ in throw CancellationError() }.probe.probe(connector, grant)
            XCTFail("probe must throw")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
        XCTAssertEqual(busy.classify(URLError(.timedOut)).kind, .transient)
        for (status, kind) in [(401, FailureKind.signIn), (403, .signIn), (408, .transient), (429, .transient), (500, .transient),
                               (599, .transient), (400, .rejected), (404, .rejected), (600, .rejected)] {
            XCTAssertEqual(HttpStatus(code: status).kind, kind, String(status))
        }
        XCTAssertNil(HttpStatus.of(FakeError.down))
        XCTAssertEqual(HttpStatus.of(StatusFailure(status: 7)), HttpStatus(code: 7))
    }

    @MainActor
    func testKeyAccessConnectsThroughTheHubAndTrimsTheFields() async throws {
        let checks: [any ConnectionCheckPort] = [
            StubCheck(catalogID: "clickup", body: { _ in "alice" }),
            StubCheck(catalogID: "airtable", body: { values in
                guard values["base"] == "appABCDEFGHIJKLMN" else { throw KeyFieldFailure(field: "base") }
                return nil
            }),
            StubCheck(catalogID: "unknown", body: { _ in nil }),
        ]
        let providers = KeyAccess.all(checks: checks, catalog: ConnectorCatalogStore.standard)
        XCTAssertEqual(providers.map(\.id), ["airtable", "clickup"])
        let rig = try Rig.make(sockets: [], providers: providers)
        let sockets = rig.connections.setup.sockets
        XCTAssertEqual(sockets.map(\.id), ["socket.airtable", "socket.clickup"])
        XCTAssertEqual(sockets.map(\.owner), [.company, .person("p1")])
        guard case .key(let fields) = sockets[1].way else { return XCTFail("way") }
        XCTAssertEqual(fields, [Field(id: "token", title: "settings.service.clickup.field.token", secret: true)])
        let connector = try await rig.connections.setup.add(sockets[1], input: .fields(["token": "  abc \n"]))
        XCTAssertEqual(connector.account, "alice")
        XCTAssertEqual(try rig.keychain.get(KeySlot(connector: connector.id, name: "token")), "abc")
        do {
            _ = try await rig.connections.setup.add(sockets[0], input: .fields(["base": "bad", "token": "t"]))
            XCTFail("add must throw")
        } catch {
            guard case .probeFailed(let hint) = error else { return XCTFail("error \(error)") }
            XCTAssertEqual(hint.text, "hub.hint.key.fields.invalid")
            XCTAssertEqual(hint.detail, "base")
        }
        let company = try await rig.connections.setup.add(sockets[0], input: .fields(["base": "appABCDEFGHIJKLMN", "token": "t"]))
        XCTAssertEqual(company.owner, .company)
        XCTAssertEqual(company.account, "airtable")
        let readings = ConnectorReadEngine.readAll(ConnectorCatalogStore.standard, setup: rig.connections.setup, rules: rig.connections.rules)
        XCTAssertEqual(readings.map(\.state).filter { $0 == .connected }.count, 2)
        let held = ConnectorReadEngine.values(of: try XCTUnwrap(readings.first { $0.info.id == "airtable" }), keychain: rig.keychain)
        XCTAssertEqual(held, ConnectorValues(text: ["base": "appABCDEFGHIJKLMN"]))
        XCTAssertEqual(ConnectorReadEngine.values(of: try XCTUnwrap(readings.first { $0.info.id == "sevdesk" }), keychain: rig.keychain), .none)
    }

    @MainActor
    func testClaudeCredentialReadsTheKeyAndLeavesTheModelOpenUntilOneIsPicked() async throws {
        let providers = KeyAccess.all(checks: [StubCheck(catalogID: "claude", body: { _ in nil })], catalog: ConnectorCatalogStore.standard)
        let rig = try Rig.make(sockets: [], providers: providers)
        let credential = ClaudeCredential(setup: rig.connections.setup, keychain: rig.keychain)
        XCTAssertNil(credential.current())
        let socket = try XCTUnwrap(rig.connections.setup.sockets.first)
        let connector = try await rig.connections.setup.add(socket, input: .fields(["key": "sk-test", "model": ""]))
        XCTAssertEqual(credential.current(), ClaudeKey(apiKey: "sk-test"))
        guard case .key(let fields) = socket.way else { return XCTFail("claude offers a key form") }
        XCTAssertEqual(fields.map(\.id), ["key"])
        try rig.keychain.put("other-model", at: KeySlot(connector: connector.id, name: "model"))
        XCTAssertEqual(credential.current(), ClaudeKey(apiKey: "sk-test", model: "other-model"))
        rig.keychain.setUnreadable(true)
        XCTAssertNil(credential.current())
        rig.keychain.setUnreadable(false)
        try await rig.connections.setup.remove(connector.id)
        XCTAssertNil(credential.current())
    }

    func testLinkStateMapsAndCombinesBySeverity() {
        XCTAssertEqual(LinkState(.created), .notConnected)
        XCTAssertEqual(LinkState(.connecting), .connecting)
        XCTAssertEqual(LinkState(.connected(probed: .distantPast)), .connected)
        XCTAssertEqual(LinkState(.working), .working)
        XCTAssertEqual(LinkState(.failed(Hint(text: "x"))), .failed)
        XCTAssertEqual(LinkState(.keychainUnreadable), .unreadable)
        XCTAssertEqual(LinkState.combined([]), .notConnected)
        XCTAssertEqual(LinkState.combined([.connected, .failed, .working]), .failed)
        XCTAssertEqual(LinkState.combined([.connected, .unreadable]), .unreadable)
        XCTAssertEqual(LinkState.combined([.notConnected, .connected]), .connected)
        XCTAssertEqual(LinkState.allCases.filter(\.isBad), [.failed, .unreadable])
        XCTAssertEqual(LinkState.allCases.filter(\.isActive), [.connected, .working])
        XCTAssertEqual(LinkState.allCases.filter(\.canDisconnect), [.connected, .working, .failed])
        XCTAssertEqual(Set(LinkState.allCases.map(\.key)).count, LinkState.allCases.count)
    }

    func testCatalogLookupsAndInventory() {
        let catalog = ConnectorCatalogStore.standard
        let secrets: Set<String> = ["key", "password", "secret", "token", "shipKey"]
        for entry in catalog.entries {
            for field in entry.fields { XCTAssertEqual(field.secret, secrets.contains(field.id), entry.id + "." + field.id) }
        }
    }

    @MainActor
    func testSettingsStatePersistsEveryChoiceAndStartsWithDefaults() throws {
        let database = try SQLiteStore.inMemory()
        let state = try SettingsState(settings: SettingStore(database: database), templates: emptyTemplates())
        XCTAssertEqual(state.appearance, .system)
        XCTAssertEqual(state.destination, .mail)
        XCTAssertTrue(state.lockOn)
        XCTAssertEqual(state.lockDelay, .minutes5)
        XCTAssertEqual(state.privacy, PrivacyChoices(loadImages: false, assistantOff: false, chatFiles: true))
        XCTAssertEqual(state.profile, UserProfile())
        XCTAssertEqual(state.company["name"], "")
        state.setAppearance(.dark)
        state.setDestination(.lastOpen)
        state.setLockOn(false)
        state.setLockDelay(.immediately)
        state.updatePrivacy { $0.loadImages = true; $0.chatFiles = false; $0.assistantOff = true }
        state.updateProfile { $0.name = "Anna Berg"; $0.role = "Lead"; $0.code = "AB"; $0.phone = "123"; $0.birthdays = true }
        state.setCompany(.address, "Street 1")
        state.setImprint(.signature, "Anna")
        let again = try SettingsState(settings: SettingStore(database: database), templates: emptyTemplates())
        XCTAssertEqual(again.appearance, .dark)
        XCTAssertEqual(again.destination, .lastOpen)
        XCTAssertFalse(again.lockOn)
        XCTAssertEqual(again.lockDelay, .immediately)
        XCTAssertEqual(again.privacy, PrivacyChoices(loadImages: true, assistantOff: true, chatFiles: false))
        XCTAssertEqual(again.profile, UserProfile(name: "Anna Berg", role: "Lead", code: "AB", phone: "123", birthdays: true))
        XCTAssertEqual(again.company["address"], "Street 1")
        XCTAssertEqual(again.company["name"], "")
        XCTAssertEqual(again.imprint["signature"], "Anna")
        try database.write { db in
            try db.execute(sql: "UPDATE setting SET value = ? WHERE key = ?", arguments: [Data("garbage".utf8), SettingsKey.appearance])
        }
        XCTAssertEqual(try SettingsState(settings: SettingStore(database: database), templates: emptyTemplates()).appearance, .system)
    }

    @MainActor
    func testSignOutRemovesEveryConnectorAndReportsTheOnesThatStay() async throws {
        let rig = try Rig.make()
        let a = try await rig.connect("a@x")
        let b = try await rig.connect("b@x")
        rig.keychain.failDeletes(after: 0)
        let stuck = await SignOutEngine.run(setup: rig.connections.setup)
        XCTAssertEqual(stuck.count, 2)
        XCTAssertEqual(Set(rig.connections.setup.connectors.map(\.id)), [a.id, b.id])
        rig.keychain.failDeletes(after: nil)
        let done = await SignOutEngine.run(setup: rig.connections.setup)
        XCTAssertEqual(done, [])
        XCTAssertEqual(rig.connections.setup.connectors, [])
        XCTAssertTrue(rig.keychain.slots.isEmpty)
    }

    func testTimerCadenceTriggersExactlyOnceAfterTheTick() async throws {
        let ticker = Ticker()
        let counter = Counter()
        let cadence = TimerCadence(sleep: { await ticker.sleep($0) })
        cadence.attach { connector, capability in
            await counter.run()
            return SyncReport(connector: connector, capability: capability, result: .finished(items: 0))
        }
        cadence.plan("i1", .mail, .every(.seconds(300)))
        func wait(_ condition: @escaping @Sendable () async -> Bool) async -> Bool {
            for _ in 0..<400 {
                if await condition() { return true }
                try? await Task.sleep(for: .milliseconds(5))
            }
            return await condition()
        }
        let armed = await wait { await ticker.waiters == 1 }
        XCTAssertTrue(armed)
        let requested = await ticker.requested
        XCTAssertEqual(requested, [.seconds(300)])
        let before = await counter.calls
        XCTAssertEqual(before, 0)
        await ticker.tick()
        let fired = await wait { await counter.calls == 1 }
        XCTAssertTrue(fired)
        let rearmed = await wait { await ticker.waiters == 1 }
        XCTAssertTrue(rearmed)
        try await Task.sleep(for: .milliseconds(30))
        let after = await counter.calls
        XCTAssertEqual(after, 1)
        cadence.plan("i1", .mail, .off)
    }

    func testTimerCadenceSkipsASecondTriggerDuringARun() async throws {
        let counter = Counter()
        await counter.block()
        let cadence = TimerCadence(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        cadence.attach { connector, capability in
            await counter.run()
            return SyncReport(connector: connector, capability: capability, result: .finished(items: 0))
        }
        let first = Task { _ = await cadence.trigger("i1", .mail) }
        for _ in 0..<400 {
            if await counter.calls == 1 { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        let started = await counter.calls
        XCTAssertEqual(started, 1)
        await cadence.trigger("i1", .mail)
        let during = await counter.calls
        XCTAssertEqual(during, 1)
        await cadence.trigger("i2", .mail)
        let other = await counter.calls
        XCTAssertEqual(other, 2)
        await counter.release()
        await first.value
        await cadence.trigger("i1", .mail)
        let again = await counter.calls
        XCTAssertEqual(again, 3)
    }

    func testCostStoreKeepsOneRowPerConnectorCapabilityAndDay() throws {
        let database = try SQLiteStore.inMemory()
        let cost = CostStore(database: database)
        func date(_ day: Int, hour: Int = 12) -> Date { Date(timeIntervalSince1970: TimeInterval(day * 86_400 + hour * 3_600)) }
        cost.book(CostItem(connector: "a", capability: .mail, cost: Cost(calls: 1, bytes: 10), at: date(5, hour: 1)))
        cost.book(CostItem(connector: "a", capability: .mail, cost: Cost(calls: 2, bytes: 5, tokens: 3), at: date(5, hour: 23)))
        cost.book(CostItem(connector: "a", capability: .mail, cost: Cost(calls: 1), at: date(6)))
        cost.book(CostItem(connector: "a", capability: .files, cost: Cost(calls: 1), at: date(6)))
        let rows = try database.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM cost_day") }
        XCTAssertEqual(rows, 3)
        let (calls, bytes, tokens) = try database.read { db -> (Int, Int, Int) in
            let row = try Row.fetchOne(db, sql: "SELECT calls, bytes, tokens FROM cost_day WHERE inlet = 'a' AND capability = 'mail' AND day = 5")
            return (row?["calls"] ?? 0, row?["bytes"] ?? 0, row?["tokens"] ?? 0)
        }
        XCTAssertEqual([calls, bytes, tokens], [3, 15, 3])
        XCTAssertEqual(CostStore.day(of: date(5, hour: 0)), 5)
    }

    func testKeychainNamesFollowPrefixAndConnector() {
        let slot = KeySlot(connector: "imap-123", name: "password")
        XCTAssertEqual(KeychainStore.keychainService(for: slot, prefix: "p."), "p.hub.imap-123")
        XCTAssertEqual(KeychainStore.keychainService(for: slot), AppIdentity.keychainPrefix + "hub.imap-123")
        XCTAssertEqual(KeychainStore.account(for: slot), "password")
        let a = KeySlot(connector: "x", name: "a")
        let b = KeySlot(connector: "x", name: "b")
        XCTAssertEqual(KeychainStore.keychainService(for: a), KeychainStore.keychainService(for: b))
        XCTAssertNotEqual(KeychainStore.account(for: a), KeychainStore.account(for: b))
        XCTAssertNotEqual(KeychainStore.keychainService(for: a), KeychainStore.keychainService(for: KeySlot(connector: "y", name: "a")))
    }

    func testKeychainStoreRoundTripsAndForgets() throws {
        let store = KeychainStore(prefix: "com.johannesleoberger.alfaos.test." + UUID().uuidString + ".")
        let slot = KeySlot(connector: "probe", name: "token")
        XCTAssertNil(try store.get(slot))
        try store.put("one", at: slot)
        XCTAssertEqual(try store.get(slot), "one")
        try store.put("two", at: slot)
        XCTAssertEqual(try store.get(slot), "two")
        try store.delete(slot)
        XCTAssertNil(try store.get(slot))
        try store.delete(slot)
    }

    func testSettingStoreRemovesByLiteralPrefix() throws {
        let store = SettingStore(database: try SQLiteStore.inMemory())
        for key in ["a_b|1", "axb|1", "a%|2", "a%c|3", "z"] { try store.put(key, Data([1])) }
        try store.remove(withPrefix: "a_")
        XCTAssertEqual(Set(try store.all().keys), ["axb|1", "a%|2", "a%c|3", "z"])
        try store.remove(withPrefix: "a%")
        XCTAssertEqual(Set(try store.all().keys), ["axb|1", "z"])
        try store.put("ax", Data([1]))
        try store.remove(key: "ax")
        XCTAssertEqual(Set(try store.all().keys), ["axb|1", "z"])
        try store.store(5, forKey: "n")
        XCTAssertEqual(SettingEngine.decoded(try store.all()["n"], as: Int.self), 5)
        XCTAssertNil(SettingEngine.decoded(Data("x".utf8), as: Int.self))
        XCTAssertNil(SettingEngine.decoded(nil, as: Int.self))
    }

    func testLegacyImportCopiesOnceAndNeverTouchesTheOldData() throws {
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("hub.sqlite")
        let connector = Connector(id: "g1", provider: "google", capabilities: [.mail], owner: .company, title: "T", account: "a@x")
        let entry = ReportEntry(connector: "g1", event: .probe, at: Date(timeIntervalSince1970: 5), ok: true)
        let legacy = try DatabaseQueue(path: file.path)
        try legacy.write { db in
            try db.execute(sql: "CREATE TABLE inlet (id TEXT PRIMARY KEY, json BLOB NOT NULL)")
            try db.execute(sql: "CREATE TABLE key_slot (inlet TEXT NOT NULL, name TEXT NOT NULL, PRIMARY KEY (inlet, name))")
            try db.execute(sql: """
                CREATE TABLE inlet_report (
                    seq INTEGER PRIMARY KEY AUTOINCREMENT, inlet TEXT NOT NULL, at REAL NOT NULL, json BLOB NOT NULL)
                """)
            try db.execute(sql: "CREATE TABLE setting (key TEXT PRIMARY KEY, value BLOB NOT NULL)")
            try db.execute(sql: """
                CREATE TABLE cost_day (
                    inlet TEXT NOT NULL, capability TEXT NOT NULL, day INTEGER NOT NULL,
                    calls INTEGER NOT NULL DEFAULT 0, bytes INTEGER NOT NULL DEFAULT 0, tokens INTEGER NOT NULL DEFAULT 0,
                    PRIMARY KEY (inlet, capability, day))
                """)
            try db.execute(sql: "INSERT INTO inlet (id, json) VALUES ('g1', ?)", arguments: [try JSONEncoder().encode(connector)])
            try db.execute(sql: "INSERT INTO inlet (id, json) VALUES ('bad', ?)", arguments: [Data("garbage".utf8)])
            try db.execute(sql: "INSERT INTO key_slot (inlet, name) VALUES ('g1', 'token'), ('gone', 'token')")
            try db.execute(sql: "INSERT INTO inlet_report (inlet, at, json) VALUES ('g1', 5, ?)", arguments: [try JSONEncoder().encode(entry)])
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('cadence|g1|mail', ?)", arguments: [try JSONEncoder().encode(Cadence.manual)])
            try db.execute(sql: "INSERT INTO cost_day VALUES ('g1', 'mail', 20000, 3, 40, 5)")
        }
        let before = try Data(contentsOf: file)
        let suite = "legacy-import-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("dark", forKey: SettingsKey.appearance)
        defaults.set("settings", forKey: SettingsKey.startDestination)
        defaults.set(false, forKey: SettingsKey.lockOn)
        defaults.set("minute1", forKey: SettingsKey.lockDelay)
        defaults.set(true, forKey: SettingsKey.loadImages)
        defaults.set("Ada", forKey: SettingsKey.identityName)
        defaults.set(true, forKey: SettingsKey.birthdays)
        defaults.set("Firm", forKey: CompanyEntry.name.storageKey)
        defaults.set("nonsense", forKey: SettingsKey.lockDelay + "x")
        defaults.set(7, forKey: SettingsKey.assistantOff)
        let database = try SQLiteStore.inMemory()
        let store = LegacyImportStore(database: database, defaults: defaults, legacyFile: file)
        let first = try store.run()
        XCTAssertEqual(first.outcome, .partial)
        XCTAssertEqual([first.connectors, first.slots, first.reports, first.settings, first.costDays, first.preferences], [1, 1, 1, 1, 1, 8])
        XCTAssertEqual(Set(first.skipped), ["inlet:bad", "key_slot:gone", "default:" + SettingsKey.assistantOff])
        func snapshot() throws -> [String] {
            try database.read { db in
                try Row.fetchAll(db, sql: """
                    SELECT 'i:' || id || (json = json) FROM inlet UNION ALL SELECT 's:' || inlet || name FROM key_slot
                    UNION ALL SELECT 'r:' || inlet || at FROM inlet_report UNION ALL SELECT 'k:' || key || hex(value) FROM setting
                    UNION ALL SELECT 'c:' || inlet || day || calls FROM cost_day
                    """).map { $0[0] as String }.sorted()
            }
        }
        let stored = try snapshot()
        XCTAssertEqual(try ConnectorStore(database: database).load().map(\.id), ["g1"])
        XCTAssertEqual(try ConnectorStore(database: database).slots(of: "g1"), ["token"])
        let values = try SettingStore(database: database).all()
        XCTAssertEqual(SettingEngine.decoded(values[SettingsKey.appearance], as: String.self), "dark")
        XCTAssertEqual(SettingEngine.decoded(values[SettingsKey.lockOn], as: Bool.self), false)
        XCTAssertEqual(SettingEngine.decoded(values[CompanyEntry.name.storageKey], as: String.self), "Firm")
        XCTAssertNil(values[SettingsKey.assistantOff])
        XCTAssertEqual(SettingEngine.decoded(values[SettingsKey.legacyImportDone], as: LegacyImportResult.self), first)
        defaults.set("light", forKey: SettingsKey.appearance)
        try legacy.write { db in try db.execute(sql: "INSERT INTO key_slot (inlet, name) VALUES ('g1', 'extra')") }
        let again = try store.run()
        XCTAssertEqual(again, first)
        XCTAssertEqual(try snapshot(), stored)
        XCTAssertEqual(try Data(contentsOf: file).count, before.count)
    }

    func testLegacyImportWithoutOldFileMarksNoneAndMismatchedSchemaImportsWhatFits() throws {
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let suite = "legacy-import-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let missing = folder.appendingPathComponent("missing.sqlite")
        let database = try SQLiteStore.inMemory()
        let none = try LegacyImportStore(database: database, defaults: defaults, legacyFile: missing).run()
        XCTAssertEqual(none.outcome, .none)
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.path))
        XCTAssertEqual(try LegacyImportStore(database: database, defaults: defaults, legacyFile: missing).run(), none)
        let garbage = folder.appendingPathComponent("garbage.sqlite")
        try Data("not a database at all, just bytes".utf8).write(to: garbage)
        let broken = try LegacyImportStore(database: try SQLiteStore.inMemory(), defaults: defaults, legacyFile: garbage).run()
        XCTAssertEqual(broken.outcome, .none)
        XCTAssertFalse(broken.skipped.isEmpty)
        let odd = folder.appendingPathComponent("odd.sqlite")
        let queue = try DatabaseQueue(path: odd.path)
        try queue.write { db in
            try db.execute(sql: "CREATE TABLE setting (key TEXT PRIMARY KEY, value BLOB NOT NULL)")
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('limit|mail', ?)", arguments: [Data("5".utf8)])
            try db.execute(sql: "CREATE TABLE cost_day (inlet TEXT NOT NULL)")
        }
        let target = try SQLiteStore.inMemory()
        let partial = try LegacyImportStore(database: target, defaults: defaults, legacyFile: odd).run()
        XCTAssertEqual(partial.outcome, .partial)
        XCTAssertEqual(partial.settings, 1)
        XCTAssertEqual(Set(partial.skipped), ["table:inlet", "table:key_slot", "table:inlet_report", "table:cost_day"])
        XCTAssertNotNil(try SettingStore(database: target).all()["limit|mail"])
    }
}

extension HubTests {
    private static let exportSentinel = "SENTINEL-SECRET-7f3a"

    private func exportBytes(_ text: String) -> Data { Data(text.utf8) }

    private func exportFixture() -> ExportSource {
        let secret = Self.exportSentinel
        var source = ExportSource(generatedAt: Date(timeIntervalSince1970: 1_700_000_000))
        source.settings = [
            "settings.identity.name": exportBytes("\"Jo\""),
            "settings.company.name": exportBytes("\"Firma\""),
            "settings.mailbox.name.a1": exportBytes("\"Box\""),
            "appearance": exportBytes("\"dark\""),
            "settings.api.token": exportBytes("\"\(secret)\""),
            "settings.keychain.slot": exportBytes("\"\(secret)\""),
            "google.refreshToken": exportBytes("\"\(secret)\""),
            "unlisted.key": exportBytes("\"SENTINEL-UNLISTED\""),
        ]
        source.contacts = exportBytes("[{\"name\":\"A\",\"address\":\"a@b.c\",\"accessToken\":\"\(secret)\",\"password\":\"\(secret)\"}]")
        source.tables[.services] = [[
            "id": .text("a1"),
            "json": .blob(exportBytes("{\"id\":\"a1\",\"provider\":\"google\",\"state\":{\"failed\":{\"refresh_token\":\"\(secret)\"}}}")),
        ]]
        source.tables[.chatMessages] = [[
            "id": .text("c1"), "role": .text("user"),
            "blocksJSON": .blob(exportBytes("[{\"type\":\"text\",\"text\":\"Hallo\",\"apiKey\":\"\(secret)\"}]")),
        ]]
        source.tables[.mailDrafts] = [[
            "id": .text("d1"), "inlet": .text("a1"),
            "draft": .blob(exportBytes("{\"subject\":\"S\",\"attachments\":[{\"filename\":\"f.pdf\",\"data\":\"QUJDREVGRw==\"}]}")),
        ]]
        return source
    }

    private func exportText(_ files: [ZipArchive.File]) -> String {
        files.map { String(decoding: $0.data, as: UTF8.self) }.joined(separator: "\n")
    }

    private func archiveEntries(_ data: Data) -> [String: Data]? {
        let bytes = [UInt8](data)
        func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        guard bytes.count >= 22, u32(bytes.count - 22) == 0x06054B50 else { return nil }
        let count = u16(bytes.count - 22 + 10)
        var at = u32(bytes.count - 22 + 16)
        var result: [String: Data] = [:]
        for _ in 0..<count {
            guard u32(at) == 0x02014B50 else { return nil }
            let crc = u32(at + 16)
            let size = u32(at + 24)
            let nameLength = u16(at + 28)
            let offset = u32(at + 42)
            let name = String(decoding: bytes[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self)
            guard u32(offset) == 0x04034B50 else { return nil }
            let start = offset + 30 + u16(offset + 26) + u16(offset + 28)
            let payload = Data(bytes[start..<(start + size)])
            guard Int(ZipArchive.checksum(payload)) == crc else { return nil }
            result[name] = payload
            at += 46 + nameLength + u16(at + 30) + u16(at + 32)
        }
        return result
    }

    func testExportNeverCarriesSecrets() {
        let files = ExportEngine.files(from: exportFixture())
        let text = exportText(files)
        XCTAssertFalse(text.contains(Self.exportSentinel))
        XCTAssertFalse(text.contains("SENTINEL-UNLISTED"))
        XCTAssertFalse(text.contains("QUJDREVGRw=="))
        XCTAssertTrue(text.contains("Jo"))
        XCTAssertTrue(text.contains("Hallo"))
        XCTAssertTrue(text.contains("a@b.c"))
        XCTAssertTrue(files.contains { $0.path == "manifest.json" })
    }

    func testExportListsOnlyVettedColumns() {
        for table in ExportTable.allCases {
            XCTAssertFalse(table.columns.contains { ExportEngine.isSecret($0) }, table.sqlName)
            XCTAssertFalse(ExportEngine.isSecret(table.sqlName))
        }
        XCTAssertFalse(ExportTable.allCases.contains { $0.sqlName == "key_slot" })
        for name in ["refresh_token", "accessToken", "client_secret", "Password", "apiKey", "Authorization", "keychainSlot"] {
            XCTAssertTrue(ExportEngine.isSecret(name), name)
        }
        for name in ["subject", "signature", "name", "address"] {
            XCTAssertFalse(ExportEngine.isSecret(name), name)
        }
    }

    func testExportPathsStayInsideTheArchive() {
        var source = ExportSource(generatedAt: Date())
        source.tables[.mailMessages] = [
            ["inlet": .text("../../etc"), "id": .text("1")],
            ["inlet": .text("/abs/olute"), "id": .text("2")],
        ]
        source.rawMails = [
            ExportRawMail(connector: "../x", id: "../../1", data: exportBytes("a")),
            ExportRawMail(connector: "../x", id: "..%2F..%2F1", data: exportBytes("b")),
            ExportRawMail(connector: "", id: "", data: exportBytes("c")),
        ]
        let paths = ExportEngine.files(from: source).map(\.path)
        XCTAssertEqual(Set(paths).count, paths.count)
        for path in paths {
            XCTAssertFalse(path.hasPrefix("/"), path)
            XCTAssertFalse(path.split(separator: "/").contains { $0.hasPrefix("..") || $0.isEmpty }, path)
        }
        XCTAssertEqual(ExportEngine.component("../.."), "_..")
        XCTAssertEqual(ExportEngine.component(".."), "_")
        XCTAssertEqual(ExportEngine.component("a b/ü"), "a_b__")
    }

    func testArchiveRoundTrip() throws {
        XCTAssertEqual(ZipArchive.checksum(exportBytes("123456789")), 0xCBF4_3926)
        let files = [
            ZipArchive.File(path: "a.json", data: exportBytes("{\"x\":1}")),
            ZipArchive.File(path: "mail/\u{00FC}/b.eml", data: Data((0..<5000).map { UInt8($0 % 251) })),
            ZipArchive.File(path: "empty.txt", data: Data()),
        ]
        let archive = try ZipArchive.archive(files, at: Date())
        let entries = try XCTUnwrap(archiveEntries(archive))
        XCTAssertEqual(entries.count, files.count)
        for file in files { XCTAssertEqual(entries[file.path], file.data) }
        let all = try ZipArchive.archive(ExportEngine.files(from: exportFixture()), at: Date())
        XCTAssertNotNil(archiveEntries(all))
    }

    func testExportStoreReadsOnlyListedData() throws {
        let folder = HubTests.scratch("export-")
        defer { try? FileManager.default.removeItem(at: folder) }
        let contacts = Data("[{\"name\":\"A\",\"address\":\"a@b.c\"}]".utf8)
        let missing = ExportStore(directory: folder, database: try SQLiteStore.inMemory())
        XCTAssertFalse(missing.isAvailable)
        XCTAssertThrowsError(try missing.collect(at: Date(), contacts: contacts))
        let database = try DatabaseStore.open(in: folder)
        let store = ExportStore(directory: folder, database: database)
        let secret = Self.exportSentinel
        try database.write { db in
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES (?, ?)",
                           arguments: ["settings.identity.name", Data("\"Jo\"".utf8)])
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES (?, ?)",
                           arguments: ["settings.api.token", Data("\"\(secret)\"".utf8)])
            try db.execute(sql: "INSERT INTO key_slot (inlet, name) VALUES ('a1', 'refreshTokenSlot')")
            try db.execute(sql: """
                INSERT INTO mail_pop (inlet, uid, folder, head, snippet, attachments, raw, seen, flagged, hidden, onServer, receivedAt, fetchedAt)
                VALUES ('a1', '7', 'INBOX', x'00', 'Hi', x'5B5D', ?, 1, 0, 0, 1, 1, 1)
                """, arguments: [Data("From: x\n\nhello".utf8)])
        }
        XCTAssertTrue(store.isAvailable)
        let files = ExportEngine.files(from: try store.collect(at: Date(), contacts: contacts))
        let text = exportText(files)
        XCTAssertFalse(text.contains(secret))
        XCTAssertFalse(text.contains("refreshTokenSlot"))
        XCTAssertTrue(text.contains("Jo"))
        XCTAssertTrue(text.contains("a@b.c"))
        XCTAssertEqual(files.first { $0.path == "mail/a1/pop/7.eml" }?.data, Data("From: x\n\nhello".utf8))
        let archive = try ZipArchive.archive(files, at: Date())
        let target = folder.appendingPathComponent("out.zip")
        try store.save(archive, to: target)
        XCTAssertEqual(try Data(contentsOf: target), archive)
        XCTAssertThrowsError(try store.save(archive, to: folder.appendingPathComponent("missing/out.zip")))
    }
}

extension HubTests {
    static func scratch(_ prefix: String) -> URL {
        URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(prefix + UUID().uuidString, isDirectory: true)
    }

    private func storedState(_ rig: Rig) throws -> ConnectorState {
        try XCTUnwrap(ConnectorStore(database: rig.database).load().first?.state)
    }

    @MainActor
    func testSyncNowReportsFinishedSkippedAndFailedInsteadOfTheTimestamp() async throws {
        let rig = try Rig.make()
        let connector = try await rig.connect("a@x")
        let first = await rig.connections.rules.syncNow(connector.id, .mail)
        XCTAssertEqual(first.result, .finished(items: 1))
        let gate = Gate()
        rig.provider.ping.setGate(gate)
        let running = Task { @MainActor in await rig.connections.rules.syncNow(connector.id, .mail) }
        let started = await until { rig.provider.ping.calls == 2 }
        XCTAssertTrue(started)
        let second = await rig.connections.rules.syncNow(connector.id, .mail)
        XCTAssertEqual(second.result, .skipped)
        await gate.release()
        let third = await running.value
        XCTAssertEqual(third.result, .finished(items: 1))
        rig.provider.ping.setGate(nil)
        rig.provider.ping.setFailure(FakeError.refused)
        let failed = await rig.connections.rules.syncNow(connector.id, .mail)
        guard case .failed = failed.result else { return XCTFail("result \(failed.result)") }
    }

    @MainActor
    func testAFailureOfOneJobIsKeptWhenAParallelJobSucceedsAfterwards() async throws {
        let rig = try Rig.make(capabilities: [.mail, .files], sockets: [Rig.filesSocket])
        let connector = try await rig.connect("a@x", socket: Rig.filesSocket)
        let gate = Gate()
        rig.provider.setFilesGate(gate)
        let files = Task { @MainActor in await rig.cadence.trigger(connector.id, .files) }
        let started = await until { rig.connections.rules.queue.count == 1 }
        XCTAssertTrue(started)
        rig.provider.ping.setFailure(FakeError.refused)
        await rig.cadence.trigger(connector.id, .mail)
        guard case .failed = rig.connections.setup.connectors[0].state else { return XCTFail("state") }
        await gate.release()
        let report = await files.value
        XCTAssertEqual(report.result, .finished(items: 1))
        guard case .failed = rig.connections.setup.connectors[0].state else { return XCTFail("state after") }
        guard case .failed = try storedState(rig) else { return XCTFail("stored") }
    }

    func testLegacyConnectorStatesDecodeToDefinedRemovableStates() throws {
        func decode(_ json: String) throws -> ConnectorState {
            try JSONDecoder().decode(ConnectorState.self, from: Data(json.utf8))
        }
        XCTAssertEqual(try decode(#"{"orphaned":{}}"#), .keychainUnreadable)
        XCTAssertEqual(try decode(#"{"locked":{}}"#), .keychainUnreadable)
        XCTAssertEqual(try decode(#"{"signedIn":{}}"#), .connected(probed: .distantPast))
        XCTAssertTrue(try decode(#"{"orphaned":{}}"#).canRenew)
        let states: [ConnectorState] = [.created, .connecting, .connected(probed: Date(timeIntervalSince1970: 5)), .working,
                                    .failed(Hint(text: "hub.hint.x", detail: "d")), .keychainUnreadable]
        for state in states {
            let data = try JSONEncoder().encode(state)
            XCTAssertEqual(try JSONDecoder().decode(ConnectorState.self, from: data), state)
        }
        XCTAssertThrowsError(try decode(#"{"vanished":{}}"#))
    }
}
