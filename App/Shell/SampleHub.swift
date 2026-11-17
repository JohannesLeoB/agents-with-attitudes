import Core
import Foundation
import Hub
import Mail

@MainActor
final class SampleHub: SetupPort, RulesPort, AccessPort {
    let inlets: [Inlet]
    let offers: [Offer]
    let events: AsyncStream<InletEvent>
    let queue: [SyncJob] = []
    private let connections: [String: WorldSample.Connection]

    init(_ settings: WorldSample.Settings, mail: [Inlet], offers: [Offer]) {
        let own = settings.connections.map { entry in
            let offered = offers.filter { $0.provider == entry.provider }.flatMap(\.capabilities)
            let capabilities = Set(entry.capabilities?.compactMap(Capability.init(rawValue:)) ?? offered)
            return Inlet(id: entry.id, provider: entry.provider, capabilities: capabilities, owner: .person(Assembly.localPerson.id),
                         title: entry.title, account: entry.account, state: WorldSample.state(entry.state, hint: entry.hint, probed: entry.probed))
        }
        inlets = own + mail.filter { inlet in !own.contains { $0.id == inlet.id } }
        connections = Dictionary(settings.connections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.offers = offers
        events = AsyncStream { _ in }
    }

    var keychain: SampleKeychain {
        var values: [KeySlot: String] = [:]
        for (id, entry) in connections {
            for (name, value) in entry.keys ?? [:] { values[KeySlot(inlet: id, name: name)] = value }
        }
        return SampleKeychain(values: values)
    }

    func add(_ offer: Offer, input: Input) async throws(SetupFailure) -> Inlet { throw .cancelled }

    func probe(_ inlet: Inlet.ID) async throws(SetupFailure) -> ProbeResult { ProbeResult(account: "") }

    func remove(_ inlet: Inlet.ID) async throws {}

    func revoke(_ inlet: Inlet.ID) async throws {}

    func report(for inlet: Inlet.ID) -> [ReportEntry] { connections[inlet]?.report ?? [] }

    func heldSlots(of inlet: Inlet.ID) -> Set<String> { Set(connections[inlet]?.held ?? []) }

    func cadence(_ inlet: Inlet.ID, _ capability: Capability) -> Cadence {
        connections[inlet]?.cadence.flatMap(CadenceChoice.init(rawValue:))?.cadence ?? .manual
    }

    func setCadence(_ inlet: Inlet.ID, _ capability: Capability, _ cadence: Cadence) {}

    func progress(_ inlet: Inlet.ID, _ capability: Capability) -> RunProgress? {
        guard let pair = connections[inlet]?.progress, let done = pair.first, let total = pair.last else { return nil }
        return RunProgress(done: done, total: total)
    }

    func lastSync(_ inlet: Inlet.ID, _ capability: Capability) -> Date? { connections[inlet]?.lastSync }

    func syncNow(_ inlet: Inlet.ID, _ capability: Capability) async -> SyncReport {
        SyncReport(inlet: inlet, capability: capability, result: .skipped)
    }

    func stock<T: Item>(_ kind: DataKind, as type: T.Type) -> StockState<T> { StockState(refresher: {}) }

    func port<P>(_ port: P.Type, for inlet: Inlet.ID) throws(HubFailure) -> P { throw .notConnected(inlet) }

    func inlets(for capability: Capability) -> [Inlet] {
        inlets.filter { $0.capabilities.contains(capability) && $0.state.isConnected }
    }

    func configured(for capability: Capability) -> [Inlet] {
        inlets.filter { $0.capabilities.contains(capability) }
    }

    func classify(_ error: any Error, inlet: Inlet.ID) -> Classification {
        Classification(kind: .transient, original: Original(provider: inlet, text: String(describing: error)))
    }

    func track<T>(_ inlet: Inlet.ID, _ capability: Capability, body: @MainActor (SyncReporter) async -> T) async -> T {
        await body(SyncReporter { _ in })
    }
}

struct SampleKeychain: KeychainPort {
    let values: [KeySlot: String]

    func put(_ value: String, at slot: KeySlot) throws {}

    func get(_ slot: KeySlot) throws -> String? { values[slot] }

    func delete(_ slot: KeySlot) throws {}
}
