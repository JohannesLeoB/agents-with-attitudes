import Chrome
import Core
import Design
import Hub
import SwiftUI

extension SettingsContext {
    func face(_ reading: ConnectorReading, appearance: Appearance) -> LinkFace {
        let step = reading.step
        return LinkFace(
            state: reading.state, share: ConnectorWords.share(reading.note), line: Self.note(reading.note, appearance: appearance),
            reason: Self.reason(reading.hint, appearance: appearance),
            body: reading.info.id == ClaudeCredential.provider ? appearance.text("settings.failed.body") : nil,
            fixKey: reading.state == .unreadable ? "settings.action.reenter" : "common.reconnect",
            fix: { [self] in perform(step, for: reading.info.id) })
    }

    func face(mailAccount connector: Connector, appearance: Appearance) -> LinkFace {
        let hint: Hint? = if case .failed(let hint) = connector.state { hint } else { nil }
        let id = SettingsEntry.mailAccount(connector.id).id
        let checked: LinkNote? = if case .connected(let probed) = connector.state, probed != .distantPast { .checked(probed) } else { nil }
        return LinkFace(
            state: LinkState(connector.state), line: Self.note(checked, appearance: appearance),
            reason: Self.reason(hint, appearance: appearance),
            fixKey: LinkState(connector.state) == .unreadable ? "settings.action.reenter" : "common.reconnect",
            fix: { [self] in perform(.renew(connector.id), for: id) })
    }

    func perform(_ step: ConnectorStep, for id: String) {
        guard !flow.busy else { return state.notify("settings.flow.busy") }
        flow.perform(step, for: id)
    }

    static func reason(_ hint: Hint?, appearance: Appearance) -> String {
        guard let hint else { return appearance.string(SettingsState.noResponseKey) }
        var text = appearance.string(hint.text)
        if let status = hint.original?.status { text += " (\(status))" }
        return text
    }

    static func note(_ note: LinkNote?, appearance: Appearance) -> Text? {
        switch note {
        case .checked(let date): Text(verbatim: appearance.format("settings.note.checked", RelativeDates.relative(date, appearance: appearance)))
        case .signingIn: appearance.text("settings.note.signingIn")
        case .working(let capability, let done, let total):
            Text(verbatim: appearance.format("settings.note.working", appearance.string(capability.key),
                                             done.formatted(.number.locale(appearance.locale)),
                                             total.formatted(.number.locale(appearance.locale))))
        case .failed(let at, let lastOK):
            switch (at, lastOK) {
            case (let at?, let ok?):
                Text(verbatim: appearance.format("settings.note.failed", RelativeDates.relative(at, appearance: appearance),
                                                 RelativeDates.day(ok, appearance: appearance)))
            case (let at?, nil):
                Text(verbatim: appearance.format("settings.note.failedOnly", RelativeDates.relative(at, appearance: appearance)))
            default: nil
            }
        case nil: nil
        }
    }

    func supplyRows(_ reading: ConnectorReading, appearance: Appearance) -> [SupplyRow] {
        guard !reading.connectors.isEmpty else { return supplyRows(reading, connector: nil, appearance: appearance) }
        let labeled = reading.connectors.count > 1
        return reading.connectors.flatMap { supplyRows(reading, connector: $0, labeled: labeled, appearance: appearance) }
    }

    func supplyRows(_ reading: ConnectorReading, connector: Connector?, labeled: Bool = false, appearance: Appearance) -> [SupplyRow] {
        let state = connector.map { LinkState($0.state) } ?? reading.state
        let hint: Hint? = if case .failed(let hint)? = connector?.state { hint } else { reading.hint }
        let switchable = connector != nil || reading.info.supplies.count > 1
        let asked = reading.info.access == .browser ? "settings.socket.asked" : "settings.socket.keyed"
        let asks = connector.flatMap { setup.renewal(of: $0.id) }.map { renewal in
            if case .signIn = renewal.socket.way { return true }
            return false
        } ?? false
        return reading.supplies.filter { $0.connector == connector?.id }.map { supply in
            let sub: Text? = if !supply.on {
                appearance.text(connector != nil && asks ? "settings.socket.permission" : "settings.socket.off")
            } else if connector == nil {
                appearance.text(asked)
            } else if supply.syncs {
                syncLine(supply, state: state, hint: hint, appearance: appearance)
            } else {
                nil
            }
            let name = appearance.string(supply.capability.key)
            let label = labeled ? Format.join([name, connector.map { $0.account.isEmpty ? appearance.string($0.title) : $0.account } ?? ""]) : name
            var row = SupplyRow(id: supply.id, label: Text(verbatim: label), sub: sub, on: supply.on, switchable: switchable)
            row.turn = { on in turn(reading, supply.capability, on: on, connector: connector, syncs: supply.syncs) }
            guard let id = connector?.id else { return row }
            if supply.syncs {
                row.cadence = supply.choice
                row.cadences = CadenceChoice.offered(for: supply.capability)
                row.running = supply.running
                row.pick = { [rules] choice in rules.setCadence(id, supply.capability, choice.cadence) }
                row.syncNow = { startSync(id, supply.capability) }
            } else {
                row.fixed = appearance.text(CadenceChoice.manual.key)
            }
            return row
        }
    }

    private func syncLine(_ supply: SupplyReading, state: LinkState, hint: Hint?, appearance: Appearance) -> Text {
        if supply.running { return appearance.text("settings.link.working") }
        guard let last = supply.lastSync else { return appearance.text("settings.sync.never") }
        let when = RelativeDates.relative(last, appearance: appearance)
        switch state {
        case .failed: return Text(verbatim: appearance.format("settings.sync.lastFailed", Self.reason(hint, appearance: appearance), when))
        case .connected: return Text(verbatim: appearance.format("settings.sync.lastOK", when))
        default: return Text(verbatim: appearance.format("settings.sync.last", when))
        }
    }

    private func startSync(_ connector: Connector.ID, _ capability: Capability) {
        Task {
            if case .failed = await syncNow(connector, capability) {
                state.notify("settings.toast.syncFailed", failed: true, retry: { startSync(connector, capability) })
            }
        }
    }

    func turn(_ reading: ConnectorReading, _ capability: Capability, on: Bool, connector: Connector?, syncs: Bool) {
        guard let connector else {
            var wanted = reading.on
            if on { wanted.insert(capability) } else { wanted.remove(capability) }
            guard !wanted.isEmpty else { return state.notify("settings.socket.lastOn") }
            flow.wanted[reading.info.id] = wanted
            return
        }
        var next = connector.capabilities
        if on { next.insert(capability) } else { next.remove(capability) }
        guard !next.isEmpty else {
            ask.command = .disconnect
            return
        }
        if !on, syncs {
            ask.switchOff(capability, of: connector.id)
            return
        }
        if on, !connector.capabilities.contains(capability), let renewal = setup.renewal(of: connector.id), case .signIn = renewal.socket.way {
            guard let widened = SupplyEngine.widened(renewal, to: next, among: reading.sockets) else {
                return state.failed()
            }
            guard !flow.busy else { return state.notify("settings.flow.busy") }
            flow.claim(reading.info.id)
            Task { [flow] in await flow.choose(widened.socket, values: widened.values) }
            return
        }
        setup.setCapabilities(connector.id, next)
    }

    func uses(_ reading: ConnectorReading, connector: Connector?, only: Set<Capability>? = nil, appearance: Appearance) -> [ConnectorUse] {
        guard let connector, connector.state.isConnected || LinkState(connector.state).canDisconnect else { return [] }
        let on = reading.info.supplies.filter { connector.capabilities.contains($0) && only?.contains($0) ?? true }
        var uses: [ConnectorUse] = []
        for capability in on {
            switch capability {
            case .mail: uses.append(area("mail", appearance: appearance))
            case .assistant: uses.append(area("assistant", appearance: appearance))
            case .contacts, .customers:
                if !uses.contains(where: { $0.id == SettingsSection.contacts.rawValue }) { uses.append(section(.contacts, appearance: appearance)) }
            case .files:
                if roots.current() != nil { uses.append(section(.projectFolder, appearance: appearance)) }
            default: break
            }
        }
        let tools = reading.info.providers.reduce(0) { sum, provider in
            on.reduce(sum) { $0 + self.tools.count(.connector(provider, $1)) }
        }
        if tools > 0 { uses.append(assistantTools(tools, appearance: appearance)) }
        if reading.info.id == AirtableDatasetAdapter.kind, only == nil {
            for area in areas.ids {
                guard let shelf = areas.shelves[area] else { continue }
                for dataset in shelf.datasets where dataset.link?.connector == connector.id {
                    uses.append(ConnectorUse(id: "dataset." + area + "." + dataset.id, title: dataset.name, detail: areas.title(area)) { [state] in
                        state.show(.dataset(area: area, dataset: dataset.id))
                    })
                }
            }
        }
        return uses
    }

    func folderUses(appearance: Appearance) -> [ConnectorUse] {
        guard folders.connected || folders.unreachable else { return [] }
        return [area("projects", appearance: appearance)] + (state.drawsProjects ? [area("draws", appearance: appearance)] : [])
            + [assistantTools(tools.count(.projectFolder), appearance: appearance)]
    }

    func earthUses(appearance: Appearance) -> [ConnectorUse] {
        [assistantTools(tools.count(.earth), appearance: appearance), section(.dataFlows, appearance: appearance)]
    }

    func switchOffNotice(_ reading: ConnectorReading, appearance: Appearance) -> DisconnectNotice? {
        guard ask.command == .switchOff, let off = ask.off, let connector = reading.connectors.first(where: { $0.id == off.connector }) else {
            return nil
        }
        return DisconnectNotice(name: appearance.string(off.capability.key),
                                extra: off.capability == .mail ? MailAccountCard.waiting([connector.id], context: self, appearance: appearance) : nil,
                                uses: uses(reading, connector: connector, only: [off.capability], appearance: appearance),
                                key: "settings.socket.offText")
    }

    func datasetUses(area: String, appearance: Appearance) -> [ConnectorUse] {
        [ConnectorUse(id: "area." + area, title: areas.title(area) ?? appearance.string(AreaCard.fallbackKey)) { [desk] in desk.select(area) }]
    }

    private func area(_ id: String, appearance: Appearance) -> ConnectorUse {
        ConnectorUse(id: "area." + id, title: appearance.string("area." + id)) { [desk] in desk.select(id) }
    }

    private func section(_ section: SettingsSection, appearance: Appearance) -> ConnectorUse {
        ConnectorUse(id: section.rawValue, title: appearance.string(section.key)) { [state] in state.show(.section(section)) }
    }

    private func assistantTools(_ count: Int, appearance: Appearance) -> ConnectorUse {
        ConnectorUse(id: "tools", title: appearance.string("area.assistant"),
                     detail: appearance.count("settings.connector.tools", count)) {
            [state] in state.show(.section(.assistant))
        }
    }
}
