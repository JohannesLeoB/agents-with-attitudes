import Core
import Foundation

@MainActor
public protocol AccessPort: AnyObject {
    func records<T: SyncRecord>(_ kind: DataKind, as type: T.Type) -> RecordFeedState<T>
    func port<P>(_ port: P.Type, for connector: Connector.ID) throws(HubFailure) -> P
    func connectors(for capability: Capability) -> [Connector]
    func configured(for capability: Capability) -> [Connector]
    func classify(_ error: any Error, connector: Connector.ID) -> Classification
    func track<T>(_ connector: Connector.ID, _ capability: Capability, body: @MainActor (SyncReporter) async -> T) async -> T
    var events: AsyncStream<ConnectorEvent> { get }
}

@MainActor
public protocol SetupPort: AnyObject {
    var connectors: [Connector] { get }
    var sockets: [Socket] { get }
    func add(_ socket: Socket, input: Input) async throws(SetupFailure) -> Connector
    func probe(_ connector: Connector.ID) async throws(SetupFailure) -> ProbeResult
    func remove(_ connector: Connector.ID) async throws
    func revoke(_ connector: Connector.ID) async throws
    func report(for connector: Connector.ID) -> [ReportEntry]
    func heldSlots(of connector: Connector.ID) -> Set<String>
    func setValue(_ value: String?, for name: String, of connector: Connector.ID) throws
    func setCapabilities(_ connector: Connector.ID, _ capabilities: Set<Capability>)
    func renewals(of connector: Connector.ID) -> Int
}

extension SetupPort {
    public func renewals(of connector: Connector.ID) -> Int { 0 }

    public func renewal(of id: Connector.ID) -> Renewal? {
        RenewalEngine.renewal(of: id, connectors: connectors, sockets: sockets)
    }
}

@MainActor
public protocol RulesPort: AnyObject {
    func syncs(_ capability: Capability) -> Bool
    func cadence(_ connector: Connector.ID, _ capability: Capability) -> Cadence
    func setCadence(_ connector: Connector.ID, _ capability: Capability, _ cadence: Cadence)
    var queue: [SyncJob] { get }
    func progress(_ connector: Connector.ID, _ capability: Capability) -> RunProgress?
    func lastSync(_ connector: Connector.ID, _ capability: Capability) -> Date?
    @discardableResult
    func syncNow(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport
}

public protocol CadencePort: Sendable {
    func attach(_ runner: @escaping SyncPort)
    func plan(_ connector: Connector.ID, _ capability: Capability, _ cadence: Cadence)
    @discardableResult
    func trigger(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport
}

public typealias SyncPort = @Sendable (Connector.ID, Capability) async -> SyncReport

public protocol CostPort: Sendable {
    func book(_ item: CostItem)
}

public protocol KeychainPort: Sendable {
    func put(_ value: String, at slot: KeySlot) throws
    func get(_ slot: KeySlot) throws -> String?
    func delete(_ slot: KeySlot) throws
}

@MainActor
protocol RecordFeedPort: AnyObject {
    func begin()
    func end()
    func apply(connector: Connector.ID, records: [any SyncRecord], at: Date)
    func drop(connector: Connector.ID)
    func disturb(_ hint: Hint)
}

public protocol ExportPort: Sendable {
    var isAvailable: Bool { get }
    func collect(at date: Date, contacts: Data?) throws(ExportFailure) -> ExportSource
    func save(_ data: Data, to url: URL) throws(ExportFailure)
}
