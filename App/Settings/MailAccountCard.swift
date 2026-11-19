import Chrome
import Core
import Design
import Hub
import Mail
import SwiftUI

struct MailAccountCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let connector: Connector
    let reading: ConnectorReading
    var disconnecting = false

    private var flow: AccountFlow { context.flow }

    private var id: String { SettingsEntry.mailAccount(connector.id).id }

    var body: some View {
        let uses = context.uses(reading, connector: connector, appearance: appearance)
        VStack(spacing: 0) {
            if flow.actedOn == id, flow.form == nil {
                ConnectorProgress(flow: flow, checked: flow.checked == connector.id)
            }
            LinkStateRows(face: context.face(mailAccount: connector, appearance: appearance), busy: flow.busy)
            if disconnecting {
                DisconnectNotice(name: connector.account.isEmpty ? appearance.string(connector.title) : connector.account,
                                 extra: Self.waiting([connector.id], context: context, appearance: appearance), uses: uses)
            }
            context.switchOffNotice(reading, appearance: appearance)
            FieldRow(label: appearance.text("settings.row.access")) {
                SettingsValue(text: Text(verbatim: appearance.format(reading.info.companyOwned ? "settings.access.company" : "settings.access.personal",
                                                                     appearance.string(reading.info.access.key))))
            }
            if let socket = flow.form, flow.actedOn == id, reading.info.providers.contains(socket.provider) {
                AddEditor(flow: flow, sockets: reading.sockets, socket: socket, added: { context.state.notify("settings.toast.accountAdded") })
            }
            SupplyBlock(rows: context.supplyRows(reading, connector: connector, appearance: appearance))
            UsedByBlock(uses: uses)
        }
    }

    static func question(_ connector: Connector, appearance: Appearance) -> String {
        appearance.format(ConnectorWords.disconnectAsk, connector.account.isEmpty ? appearance.string(connector.title) : connector.account)
    }

    static func waiting(_ connectors: [Connector.ID], context: SettingsContext, appearance: Appearance) -> String? {
        let count = connectors.reduce(0) { $0 + context.inbox.unsent($1) }
        let local = connectors.contains(where: context.inbox.inboxOnly) ? appearance.string("settings.disconnect.local") : nil
        let unsent = count == 0 ? nil : count == 1 ? appearance.string("settings.disconnect.waiting.one")
            : appearance.format("settings.disconnect.waiting.other", Format.number(count))
        let text = [local, unsent].compactMap { $0 }.joined(separator: " ")
        return text.isEmpty ? nil : text
    }
}

struct MailAccountSetupCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var known: Set<Connector.ID> = []

    private var flow: AccountFlow { context.flow }

    private var id: String { SettingsSection.newMailAccount.rawValue }

    private var reading: ConnectorReading? { context.readings.first { $0.info.listsAccounts } }

    var body: some View {
        VStack(spacing: 0) {
            if let reading {
                if let socket = flow.form, flow.actedOn == id, reading.info.providers.contains(socket.provider) {
                    AddEditor(flow: flow, sockets: reading.sockets, socket: socket, added: added, cancelled: cancelled)
                } else {
                    if flow.actedOn == id { ConnectorProgress(flow: flow, checked: false) }
                    FieldRow(label: Text(verbatim: ""), line: false) {
                        TextButton(label: appearance.text("settings.accounts.add"), kind: .accent, disabled: flow.busy || reading.sockets.isEmpty) {
                            open(reading)
                        }
                    }
                }
            }
        }
        .onAppear {
            known = Set(context.mailAccounts(context.readings).map(\.id))
            if flow.form == nil, !flow.busy, let reading { open(reading) }
        }
    }

    private func open(_ reading: ConnectorReading) {
        flow.claim(id)
        flow.open(reading.sockets)
    }

    private func added() {
        context.state.notify("settings.toast.accountAdded")
        if let fresh = context.mailAccounts(context.readings).first(where: { !known.contains($0.id) }) {
            context.state.open(SettingsEntry.mailAccount(fresh.id).id)
        }
    }

    private func cancelled() {
        if let first = context.mailAccounts(context.readings).first {
            context.state.open(SettingsEntry.mailAccount(first.id).id)
        } else {
            context.state.close()
        }
    }
}
