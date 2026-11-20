import Core
import Foundation
import Hub
import Mail
import Observation

@MainActor
@Observable
final class SampleHub: SetupPort, RulesPort, AccessPort {
    private(set) var connectors: [Connector]
    let sockets: [Socket]
    let events: AsyncStream<ConnectorEvent>
    let queue: [SyncJob] = []
    private let connections: [String: WorldSample.Connection]

    init(_ settings: WorldSample.Settings, mail: [Connector], sockets: [Socket]) {
        let own = settings.connections.map { entry in
            let offered = ConnectorCatalogStore.standard.info(forProvider: entry.provider)?.supplies ?? []
            let capabilities = Set(entry.capabilities?.compactMap(Capability.init(rawValue:)) ?? offered)
            return Connector(id: entry.id, provider: entry.provider, capabilities: capabilities, owner: .person(Assembly.localPerson.id),
                         title: entry.title, account: entry.account, state: WorldSample.state(entry.state, hint: entry.hint, probed: entry.probed))
        }
        connectors = own + mail.filter { connector in !own.contains { $0.id == connector.id } }
        connections = Dictionary(settings.connections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.sockets = sockets
        events = AsyncStream { _ in }
    }

    var keychain: SampleKeychain {
        var values: [KeySlot: String] = [:]
        for (id, entry) in connections {
            for (name, value) in entry.keys ?? [:] { values[KeySlot(connector: id, name: name)] = value }
        }
        return SampleKeychain(values: values)
    }

    func add(_ socket: Socket, input: Input) async throws(SetupFailure) -> Connector { throw .cancelled }

    func probe(_ connector: Connector.ID) async throws(SetupFailure) -> ProbeResult { ProbeResult(account: "") }

    func remove(_ connector: Connector.ID) async throws {}

    func revoke(_ connector: Connector.ID) async throws {}

    func report(for connector: Connector.ID) -> [ReportEntry] { connections[connector]?.report ?? [] }

    func heldSlots(of connector: Connector.ID) -> Set<String> { Set(connections[connector]?.held ?? []) }

    func setValue(_ value: String?, for name: String, of connector: Connector.ID) throws {}

    func setCapabilities(_ connector: Connector.ID, _ capabilities: Set<Capability>) {
        guard let index = connectors.firstIndex(where: { $0.id == connector }) else { return }
        connectors[index].capabilities = capabilities
    }

    func syncs(_ capability: Capability) -> Bool { [.mail, .files].contains(capability) }

    func cadence(_ connector: Connector.ID, _ capability: Capability) -> Cadence {
        connections[connector]?.cadence.flatMap(CadenceChoice.init(rawValue:))?.cadence ?? .manual
    }

    func setCadence(_ connector: Connector.ID, _ capability: Capability, _ cadence: Cadence) {}

    func progress(_ connector: Connector.ID, _ capability: Capability) -> RunProgress? {
        guard let pair = connections[connector]?.progress, let done = pair.first, let total = pair.last else { return nil }
        return RunProgress(done: done, total: total)
    }

    func lastSync(_ connector: Connector.ID, _ capability: Capability) -> Date? { connections[connector]?.lastSync }

    func syncNow(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport {
        SyncReport(connector: connector, capability: capability, result: .skipped)
    }

    func records<T: SyncRecord>(_ kind: DataKind, as type: T.Type) -> RecordFeedState<T> { RecordFeedState(refresher: {}) }

    func port<P>(_ port: P.Type, for connector: Connector.ID) throws(HubFailure) -> P { throw .notConnected(connector) }

    func connectors(for capability: Capability) -> [Connector] {
        connectors.filter { $0.capabilities.contains(capability) && $0.state.isConnected }
    }

    func configured(for capability: Capability) -> [Connector] {
        connectors.filter { $0.capabilities.contains(capability) }
    }

    func classify(_ error: any Error, connector: Connector.ID) -> Classification {
        Classification(kind: .transient, original: Original(provider: connector, text: String(describing: error)))
    }

    func track<T>(_ connector: Connector.ID, _ capability: Capability, body: @MainActor (SyncReporter) async -> T) async -> T {
        await body(SyncReporter { _ in })
    }
}

struct SampleKeychain: KeychainPort {
    let values: [KeySlot: String]

    func put(_ value: String, at slot: KeySlot) throws {}

    func get(_ slot: KeySlot) throws -> String? { values[slot] }

    func delete(_ slot: KeySlot) throws {}
}
