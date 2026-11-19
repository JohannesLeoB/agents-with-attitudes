import Core
import Foundation

public struct KeyAccess: ConnectorProviderPort {
    let connection: KeyConnection
    public let signIn: any SignInPort
    public let probe: any ProbePort

    init(_ connection: KeyConnection) {
        self.connection = connection
        signIn = KeySignIn(ids: connection.info.fields.map(\.id))
        probe = KeyCheck(connection: connection)
    }

    public static func all(checks: [any ConnectionCheckPort], catalog: any ConnectorCatalogPort) -> [KeyAccess] {
        checks.sorted { $0.catalogID < $1.catalogID }.compactMap { check in
            catalog.info(check.catalogID).map { KeyAccess(KeyConnection(info: $0, check: check)) }
        }
    }

    public var id: ID { connection.info.id }

    public var capabilities: Set<Capability> { Set(connection.info.supplies) }

    public var form: [Field] { connection.fields }

    public var presets: [Preset] { [] }

    public func adapter<P>(_ port: P.Type, for connector: Connector, _ grant: Grant, renewal: GrantRenewal) throws -> P {
        throw HubFailure.provider(Hint(text: HintEngine.unknownPortText, detail: String(describing: port)))
    }

    public func classify(_ error: any Error) -> Classification {
        guard let status = HttpStatus.of(error) else { return Classification.generic(error) }
        return Classification(kind: status.kind, original: Original(provider: id, status: status.code))
    }

    public func sockets(personal: Owner) -> [Socket] {
        [Socket(id: "socket." + id, provider: id, title: connection.info.nameKey, capabilities: capabilities,
               owner: connection.info.companyOwned ? .company : personal, way: .key(form))]
    }
}

struct KeySignIn: SignInPort {
    let ids: [String]

    func signIn(_ connector: Connector, input: [Field.ID: String]) async throws -> Grant {
        var values: [String: String] = [:]
        for id in ids {
            let text = (input[id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { values[id] = text }
        }
        return Grant(values: values)
    }

    func signOut(_ connector: Connector) async throws {}
}

struct KeyCheck: ProbePort {
    let connection: KeyConnection

    func probe(_ connector: Connector, _ grant: Grant) async throws -> ProbeResult {
        let id = connection.info.id
        let missing = connection.info.fields.filter { !$0.optional && (grant.values[$0.id] ?? "").isEmpty }
        guard missing.isEmpty else {
            return ProbeResult(account: connector.account, rejection: Hint(text: HintEngine.keyFieldsInvalidText, fixIn: .connector(connector.id)))
        }
        do {
            return ProbeResult(account: try await connection.check.check(KeyValues(values: grant.values)) ?? id)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as KeyFieldFailure {
            return ProbeResult(account: connector.account, rejection: Hint(
                text: HintEngine.keyFieldsInvalidText, detail: error.field, fixIn: .connector(connector.id)))
        } catch {
            if let status = HttpStatus.of(error) {
                let kind = status.kind
                guard kind != .transient else { throw status }
                let text = kind == .signIn ? HintEngine.keyRejectedText : HintEngine.keyFailedText
                let reason = (error as? any StatusErrorPort)?.reason
                let classification = Classification(kind: kind, original: Original(provider: id, status: status.code, text: reason))
                return ProbeResult(account: connector.account, rejection: Hint(
                    text: text, classification: classification, fixIn: .connector(connector.id)))
            }
            if HttpStatus.isShape(error) {
                let classification = Classification(kind: .rejected, original: Original(
                    provider: id, text: String(describing: error)))
                return ProbeResult(account: connector.account, rejection: Hint(
                    text: HintEngine.keyFailedText, classification: classification, fixIn: .connector(connector.id)))
            }
            throw error
        }
    }
}

struct KeyConnection: Sendable {
    let info: ConnectorInfo
    let check: any ConnectionCheckPort

    var fields: [Field] {
        info.fields.filter { !$0.picked }.map { Field(id: $0.id, title: info.fieldKey($0), secret: $0.secret, optional: $0.optional) }
    }
}

@MainActor
public final class ClaudeCredential {
    public static let provider = "claude"

    private let setup: any SetupPort
    private let keychain: any KeychainPort

    public init(setup: any SetupPort, keychain: any KeychainPort) {
        self.setup = setup
        self.keychain = keychain
    }

    public func current() -> ClaudeKey? {
        guard let connector = setup.connectors.first(where: { $0.provider == Self.provider && $0.state.isConnected }),
              let key = read(connector.id, "key"), !key.isEmpty else { return nil }
        let model = read(connector.id, "model") ?? ""
        return ClaudeKey(apiKey: key, model: model.isEmpty ? nil : model)
    }

    private func read(_ connector: Connector.ID, _ name: String) -> String? {
        do {
            return try keychain.get(KeySlot(connector: connector, name: name))
        } catch {
            Log.failure("KeySlotUnreadable", detail: String(describing: error))
            return nil
        }
    }
}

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

    func report(for connector: Connector.ID) -> [ReportEntry] { wrapped.report(for: connector) }

    func heldSlots(of connector: Connector.ID) -> Set<String> { wrapped.heldSlots(of: connector) }

    func setCapabilities(_ connector: Connector.ID, _ capabilities: Set<Capability>) {
        wrapped.setCapabilities(connector, capabilities)
    }
}

struct MeteredFiles: FilesPort {
    let wrapped: any FilesPort
    let meter: CostMeter

    func projectFolders() async throws -> [FileFolder] {
        meter.record()
        return try await wrapped.projectFolders()
    }

    func drives() async throws -> [FileFolder] {
        meter.record()
        return try await wrapped.drives()
    }

    func files(in folderID: String) async throws -> [FileEntry] {
        meter.record()
        return try await wrapped.files(in: folderID)
    }

    func read(_ fileID: String) async throws -> Data {
        meter.record()
        let data = try await wrapped.read(fileID)
        meter.record(calls: 0, bytes: data.count)
        return data
    }

    func put(name: String, mimeType: String, data: Data, into folderID: String) async throws -> FileEntry {
        meter.record()
        meter.record(calls: 0, bytes: data.count)
        return try await wrapped.put(name: name, mimeType: mimeType, data: data, into: folderID)
    }
}

extension PortRegistry {
    public func withFiles() -> PortRegistry {
        var registry = self
        registry.register(
            (any FilesPort).self,
            capability: .files,
            wrap: { MeteredFiles(wrapped: $0, meter: $1) },
            sync: { port, connector, _ in
                let folders = try await port.projectFolders()
                return SyncOutcome(deliveries: [.files: folders.map { ProjectFolder(connector: connector, folder: $0) }])
            }
        )
        return registry
    }
}
