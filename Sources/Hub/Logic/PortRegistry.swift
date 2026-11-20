
public struct PortRegistry: Sendable {
    private var specs: [PortSpec] = []

    public init() {}

    public mutating func register<P>(
        _ type: P.Type,
        capability: Capability,
        wrap: @escaping @Sendable (P, CostMeter) -> P = { port, _ in port },
        sync: (@Sendable (P, Connector.ID, SyncReporter) async throws -> SyncOutcome)? = nil
    ) {
        let make: @Sendable (any ConnectorProviderPort, Connector, Grant, CostMeter, GrantRenewal) throws -> Any = { provider, connector, grant, meter, renewal in
            wrap(try provider.adapter(P.self, for: connector, grant, renewal: renewal), meter)
        }
        let run: @Sendable (any ConnectorProviderPort, Connector, Grant, CostMeter, GrantRenewal, SyncReporter) async throws -> SyncOutcome = {
            provider, connector, grant, meter, renewal, reporter in
            guard let sync else { return SyncOutcome() }
            return try await sync(wrap(try provider.adapter(P.self, for: connector, grant, renewal: renewal), meter), connector.id, reporter)
        }
        let key = ObjectIdentifier(type)
        specs.removeAll { $0.key == key }
        specs.append(PortSpec(key: key, capability: capability, syncs: sync != nil, make: make, run: run))
    }

    func spec(for type: Any.Type) -> PortSpec? {
        let key = ObjectIdentifier(type)
        return specs.first { $0.key == key }
    }

    func spec(for capability: Capability) -> PortSpec? {
        specs.first { $0.capability == capability && $0.syncs } ?? specs.first { $0.capability == capability }
    }

    func syncs(_ capability: Capability) -> Bool {
        specs.contains { $0.capability == capability && $0.syncs }
    }
}

struct PortSpec: Sendable {
    let key: ObjectIdentifier
    let capability: Capability
    let syncs: Bool
    let make: @Sendable (any ConnectorProviderPort, Connector, Grant, CostMeter, GrantRenewal) throws -> Any
    let run: @Sendable (any ConnectorProviderPort, Connector, Grant, CostMeter, GrantRenewal, SyncReporter) async throws -> SyncOutcome
}
