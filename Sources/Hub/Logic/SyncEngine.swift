import Core
import Foundation

enum SyncEngine {
    enum Resolution {
        case restore
        case fail
    }

    static func key(_ connector: Connector.ID, _ capability: Capability) -> String {
        connector + "|" + capability.rawValue
    }

    static func isRunning<Keys: Sequence>(_ connector: Connector.ID, in running: Keys) -> Bool where Keys.Element == String {
        running.contains { $0.hasPrefix(connector + "|") }
    }

    static func resolution(capability: Capability, kind: FailureKind) -> Resolution {
        capability == .files || kind == .transient ? .restore : .fail
    }

    static func failureHint(for classification: Classification, connector: Connector.ID, current: ConnectorState?) -> Hint {
        if case .failed(let existing)? = current, existing.text == Hint.signInExpiredText { return existing }
        return HintEngine.hint(classification, fixIn: .connector(connector))
    }

    static func kinds(of capability: Capability) -> [DataKind] {
        DataKind.allCases.filter { $0.capability == capability }
    }
}

enum ReportEngine {
    static func entry(connector: Connector.ID, event: ReportEvent, capability: Capability?, ok: Bool, at: Date,
                      kind: FailureKind? = nil, hint: String? = nil, original: Original? = nil) -> ReportEntry {
        ReportEntry(connector: connector, event: event, capability: capability, at: at, ok: ok, kind: kind, hint: hint, original: original)
    }

    static func failureEntry(connector: Connector.ID, event: ReportEvent, capability: Capability?, hint: Hint, at: Date) -> ReportEntry {
        entry(connector: connector, event: event, capability: capability, ok: false, at: at, kind: hint.kind ?? .rejected, hint: hint.text,
              original: hint.original ?? hint.detail.map { Original(provider: "unknown", text: $0) })
    }

    static func repeatsSuccess(ok: Bool, event: ReportEvent, capability: Capability?, in entries: [ReportEntry]) -> Bool {
        guard ok else { return false }
        return entries.first { $0.event == event && $0.capability == capability }?.ok == true
    }

    static func appended(_ entry: ReportEntry, to entries: [ReportEntry], limit: Int) -> [ReportEntry] {
        Array(([entry] + entries).prefix(limit))
    }
}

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

    public static func badCount(_ readings: [ConnectorReading]) -> Int {
        readings.filter { $0.state.isBad }.count
    }

    public static func failedCount(_ readings: [ConnectorReading]) -> Int {
        readings.filter { $0.state == .failed }.count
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

enum ContactMergeEngine {
    static func merge(_ lists: [[ContactPerson]]) -> [ContactPerson] {
        var merged: [ContactPerson] = []
        var index: [String: Int] = [:]
        for person in lists.joined() {
            let key = person.address.trimmingCharacters(in: .whitespaces).lowercased()
            guard !key.isEmpty else { continue }
            if let at = index[key] {
                if merged[at].name.isEmpty, !person.name.isEmpty { merged[at] = ContactPerson(name: person.name, address: merged[at].address) }
            } else {
                index[key] = merged.count
                merged.append(person)
            }
        }
        return merged
    }
}
