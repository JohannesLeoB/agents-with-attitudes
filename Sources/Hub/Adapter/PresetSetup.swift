import Core
import Foundation

@MainActor
final class PresetSetup: SetupPort {
    private let wrapped: any SetupPort
    private let rules: any RulesPort
    private let cadences: [Capability: Cadence]

    init(wrapped: any SetupPort, rules: any RulesPort, cadences: [Capability: Cadence]) {
        self.wrapped = wrapped
        self.rules = rules
        self.cadences = cadences
    }

    var connectors: [Connector] { wrapped.connectors }

    var sockets: [Socket] { wrapped.sockets }

    func add(_ socket: Socket, input: Input) async throws(SetupFailure) -> Connector {
        let known = Set(wrapped.connectors.map(\.id))
        let connector = try await wrapped.add(socket, input: input)
        guard !known.contains(connector.id) else { return connector }
        for capability in connector.capabilities {
            if let preset = cadences[capability] { rules.setCadence(connector.id, capability, preset) }
        }
        return connector
    }

    func probe(_ connector: Connector.ID) async throws(SetupFailure) -> ProbeResult {
        try await wrapped.probe(connector)
    }

    func remove(_ connector: Connector.ID) async throws {
        try await wrapped.remove(connector)
    }

    func revoke(_ connector: Connector.ID) async throws {
        try await wrapped.revoke(connector)
    }

    func renewals(of connector: Connector.ID) -> Int {
        wrapped.renewals(of: connector)
    }

    func report(for connector: Connector.ID) -> [ReportEntry] { wrapped.report(for: connector) }

    func heldSlots(of connector: Connector.ID) -> Set<String> { wrapped.heldSlots(of: connector) }

    func setValue(_ value: String?, for name: String, of connector: Connector.ID) throws {
        try wrapped.setValue(value, for: name, of: connector)
    }

    func setCapabilities(_ connector: Connector.ID, _ capabilities: Set<Capability>) {
        wrapped.setCapabilities(connector, capabilities)
    }
}
