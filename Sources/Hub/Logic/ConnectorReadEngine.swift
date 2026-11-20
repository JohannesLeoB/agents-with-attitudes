import Core
import Foundation

public enum ConnectorReadEngine {
    @MainActor
    public static func read(_ info: ConnectorInfo, setup: any SetupPort, rules: any RulesPort,
                            wanted: Set<Capability>? = nil) -> ConnectorReading {
        let connectors = setup.connectors.filter { info.providers.contains($0.provider) }
        let sockets = setup.sockets.filter { info.providers.contains($0.provider) }
        let state = LinkState.combined(connectors.map { LinkState($0.state) })
        let lead = connectors.first { LinkState($0.state) == state }
        var hint: Hint?
        var note: LinkNote?
        if let lead {
            switch lead.state {
            case .connected(let probed):
                note = probed == .distantPast ? nil : .checked(probed)
            case .connecting:
                note = .signingIn
            case .working:
                note = info.supplies.lazy.compactMap { capability -> LinkNote? in
                    guard lead.capabilities.contains(capability), let progress = rules.progress(lead.id, capability) else { return nil }
                    return .working(capability: capability, done: progress.done, total: progress.total)
                }.first
            case .failed(let reason):
                hint = reason
                let entries = setup.report(for: lead.id)
                note = .failed(at: entries.first { !$0.ok }?.at, lastOK: entries.first { $0.ok }?.at)
            default:
                break
            }
        }
        var supplies: [SupplyReading] = []
        let running = Set(rules.queue.map { SyncEngine.key($0.connector, $0.capability) })
        if connectors.isEmpty {
            let chosen = wanted ?? Set(info.supplies)
            supplies = info.supplies.map { capability in
                SupplyReading(capability: capability, connector: nil, on: chosen.contains(capability), syncs: rules.syncs(capability),
                              choice: .manual, lastSync: nil, running: false)
            }
        }
        for connector in connectors {
            for capability in info.supplies {
                supplies.append(SupplyReading(
                    capability: capability, connector: connector.id, on: connector.capabilities.contains(capability),
                    syncs: rules.syncs(capability),
                    choice: CadenceChoice(rules.cadence(connector.id, capability)) ?? .manual,
                    lastSync: rules.lastSync(connector.id, capability),
                    running: running.contains(SyncEngine.key(connector.id, capability))))
            }
        }
        return ConnectorReading(info: info, state: state, note: note, hint: hint, connectors: connectors, sockets: sockets, supplies: supplies,
                                  heldSlots: connectors.first.map { setup.heldSlots(of: $0.id) } ?? [])
    }

    @MainActor
    public static func readAll(_ catalog: any ConnectorCatalogPort, setup: any SetupPort, rules: any RulesPort,
                               wanted: [String: Set<Capability>] = [:]) -> [ConnectorReading] {
        catalog.entries.map { read($0, setup: setup, rules: rules, wanted: wanted[$0.id]) }
    }

    public static func values(of reading: ConnectorReading, keychain: any KeychainPort) -> ConnectorValues {
        guard let connector = reading.connectors.first else { return .none }
        var values = ConnectorValues.none
        for field in reading.info.fields {
            do {
                guard let value = try keychain.get(KeySlot(connector: connector.id, name: field.id)), !value.isEmpty else { continue }
                if !field.secret { values.text[field.id] = value }
            } catch {
                Log.failure("KeySlotUnreadable", detail: String(describing: error))
            }
        }
        return values
    }
}
