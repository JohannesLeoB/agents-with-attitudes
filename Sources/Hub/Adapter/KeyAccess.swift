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

    public var pickedSlots: Set<Field.ID> { Set(connection.info.fields.filter(\.picked).map(\.id)) }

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
