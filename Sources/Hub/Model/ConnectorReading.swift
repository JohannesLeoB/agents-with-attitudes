import Core
import Design
import Foundation

public struct ConnectorReading: Identifiable, Equatable, Sendable {
    public var info: ConnectorInfo
    public var state: LinkState
    public var note: LinkNote?
    public var hint: Hint?
    public var connectors: [Connector]
    public var sockets: [Socket]
    public var supplies: [SupplyReading]
    public var heldSlots: Set<String> = []

    public var id: String { info.id }

    public var lead: Connector? { connectors.first { LinkState($0.state) == state } ?? connectors.first }

    public var leadAddress: String? {
        guard let lead, lead.capabilities.contains(.mail), !lead.account.isEmpty else { return nil }
        return lead.account
    }

    public var fixing: Connector? {
        guard case .connector(let id)? = hint?.fixIn else { return nil }
        return connectors.first { $0.id == id }
    }

    public var step: ConnectorStep { step(wanting: on) }

    public func step(wanting wanted: Set<Capability>) -> ConnectorStep {
        let lead = lead
        switch state {
        case .connected, .working, .failed, .unreadable:
            return (fixing ?? lead).map { .renew($0.id) } ?? .none
        case .notConnected:
            guard !info.listsAccounts else { return sockets.isEmpty ? .none : .add(sockets) }
            return SupplyEngine.socket(for: wanted, among: sockets).map { .add([$0]) } ?? .none
        case .connecting:
            return .none
        }
    }

    public var on: Set<Capability> { Set(supplies.filter(\.on).map(\.capability)) }
}

public enum ConnectorStep: Equatable, Sendable {
    case add([Socket])
    case renew(Connector.ID)
    case none
}

public struct SupplyReading: Identifiable, Equatable, Sendable {
    public var capability: Capability
    public var connector: Connector.ID?
    public var on: Bool
    public var syncs: Bool
    public var choice: CadenceChoice
    public var lastSync: Date?
    public var running: Bool

    public var id: String { (connector ?? "") + "|" + capability.rawValue }
}
