import Foundation

enum SetupEngine {
    static func connector(id: String, socket: Socket) -> Connector {
        Connector(id: id, provider: socket.provider, capabilities: socket.capabilities, owner: socket.owner, title: socket.title)
    }

    static func existing(socket: Socket, account: String, in connectors: [Connector]) -> Connector? {
        let address = normalized(account)
        return connectors.first { connector in
            guard normalized(connector.account) == address else { return false }
            if socket.capabilities.contains(.mail), connector.capabilities.contains(.mail) { return true }
            return connector.provider == socket.provider
        }
    }

    static func normalized(_ account: String) -> String {
        account.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func differs(_ expected: String, from account: String) -> Bool {
        let wanted = normalized(expected)
        return !wanted.isEmpty && wanted != normalized(account)
    }

    static func sorted(_ grant: Grant) -> [(key: String, value: String)] {
        grant.values.sorted { $0.key < $1.key }
    }

    static func keychainFailure(_ error: any Error) -> SetupFailure {
        if case KeychainFailure.status(let status) = error { return .keychain(status) }
        return .keychain(-1)
    }
}

enum RenewalEngine {
    static func renewal(of id: Connector.ID, connectors: [Connector], sockets: [Socket]) -> Renewal? {
        guard let connector = connectors.first(where: { $0.id == id }) else { return nil }
        let matching = sockets.filter { $0.provider == connector.provider }
        guard var socket = matching.first(where: { $0.title == connector.title && connector.capabilities.isSubset(of: $0.capabilities) })
            ?? matching.first(where: { connector.capabilities.isSubset(of: $0.capabilities) }) ?? matching.first else { return nil }
        if !connector.capabilities.isEmpty, connector.capabilities.isSubset(of: socket.capabilities) { socket.capabilities = connector.capabilities }
        var values = socket.preset?.values ?? [:]
        if case .form(let fields) = socket.way {
            for field in fields where field.holdsAccount { values[field.id] = connector.account }
        }
        if connector.capabilities.contains(.mail), !connector.account.isEmpty { values[Input.expectedAccountKey] = connector.account }
        values[Input.renewsKey] = connector.id
        return Renewal(socket: socket, values: values)
    }
}

public struct SignOutFailure: Equatable, Sendable {
    public let connector: Connector.ID
    public let reason: String
}

public enum SignOutEngine {
    @MainActor
    public static func run(setup: any SetupPort) async -> [SignOutFailure] {
        var failed: [SignOutFailure] = []
        for connector in setup.connectors {
            do { try await setup.remove(connector.id) } catch { failed.append(SignOutFailure(connector: connector.id, reason: reason(error))) }
        }
        return failed
    }

    @MainActor
    public static func retire(setup: any SetupPort) async -> [SignOutFailure] {
        var refused: [SignOutFailure] = []
        for connector in setup.connectors {
            do { try await setup.revoke(connector.id) } catch { refused.append(SignOutFailure(connector: connector.id, reason: reason(error))) }
        }
        guard refused.isEmpty else { return refused }
        return await run(setup: setup)
    }

    static func reason(_ error: any Error) -> String {
        if case KeychainFailure.status(let status) = error { return String(status) }
        let bridged = error as NSError
        return bridged.domain + " " + String(bridged.code)
    }
}

struct ProviderRouter: Sendable {
    private let providers: [String: any ConnectorProviderPort]

    init(_ providers: [any ConnectorProviderPort]) {
        var table: [String: any ConnectorProviderPort] = [:]
        for provider in providers { table[provider.id] = provider }
        self.providers = table
    }

    func provider(_ id: String) -> (any ConnectorProviderPort)? { providers[id] }

    func classify(_ error: any Error, provider id: String?) -> Classification {
        guard let id, let provider = providers[id] else { return Classification.generic(error) }
        return provider.classify(error)
    }
}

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

enum HintEngine {
    static let transientText = "hint.provider.transient"
    static let failedText = "hint.provider.failed"
    static let timeoutText = "hint.probe.timeout"
    static let signInTimeoutText = "hint.signin.timeout"
    static let unknownProviderText = "hint.provider.unknown"
    static let unknownConnectorText = "hint.inlet.unknown"
    static let unknownPortText = "hint.port.unknown"
    static let unreadableText = "hint.keychain.unreadable"
    static let unwritableText = "hint.keychain.unwritable"
    static let keyFieldsInvalidText = "hint.key.fields.invalid"
    static let keyRejectedText = "hint.key.rejected"
    static let keyFailedText = "hint.key.failed"
    static let accountMismatchText = "hint.account.mismatch"

    static func hint(_ classification: Classification, fixIn: SettingsTarget? = nil) -> Hint {
        let text: String
        switch classification.kind {
        case .transient: text = transientText
        case .signIn: text = Hint.signInExpiredText
        case .rejected: text = failedText
        }
        return Hint(text: text, classification: classification, fixIn: fixIn)
    }
}

struct HttpStatus: Error, Equatable, Sendable {
    let code: Int

    static func of(_ error: any Error) -> HttpStatus? {
        if let status = error as? HttpStatus { return status }
        if let reporting = error as? any StatusErrorPort { return HttpStatus(code: reporting.status) }
        return nil
    }

    static func isShape(_ error: any Error) -> Bool {
        error is any ShapeErrorPort
    }

    var kind: FailureKind {
        switch code {
        case 401, 403: .signIn
        case 408, 425, 429, 500...599: .transient
        default: .rejected
        }
    }
}
