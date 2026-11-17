import Chrome
import Core
import Design
import Hub
import Mail
import SwiftUI

struct MailAccountCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let inlet: Inlet
    let reading: IntegrationReading

    private var flow: AccountFlow { context.flow }

    private var id: String { SettingsEntry.mailAccount(inlet.id).id }

    var body: some View {
        let state = LinkState(inlet.state)
        VStack(spacing: 0) {
            progress
            FieldRow(label: appearance.text("settings.row.state"), sub: inlet.account.isEmpty ? nil : appearance.text(inlet.title)) {
                ConnectionStatus(state: state.connection, label: appearance.text(state.key))
            }
            notice
            FieldRow(label: appearance.text("settings.row.access"), line: !areas.isEmpty) {
                SettingsValue(text: Text(verbatim: appearance.format(reading.info.companyOwned ? "settings.access.company" : "settings.access.personal",
                                                                     appearance.string(reading.info.access.key))))
            }
            if let offer = flow.form, flow.actedOn == id, reading.info.providers.contains(offer.provider) {
                AddEditor(flow: flow, offers: reading.offers, offer: offer, added: { context.state.notify("settings.toast.accountAdded") })
            }
            SyncBlock(context: context, info: reading.info, areas: areas, state: state, hint: hint)
        }
    }

    private var areas: [AreaReading] { reading.areas.filter { $0.inlet == inlet.id } }

    private var hint: Hint? {
        if case .failed(let hint) = inlet.state { return hint }
        return nil
    }

    @ViewBuilder
    private var progress: some View {
        if flow.actedOn == id, flow.form == nil {
            MailAccountProgress(flow: flow, checked: flow.checked == inlet.id)
        }
    }

    @ViewBuilder
    private var notice: some View {
        switch inlet.state {
        case .failed(let hint):
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title", hint.line(appearance))))
                .help(hint.detail ?? "")
        case .keychainUnreadable:
            BlockNotice(kind: .failure, title: appearance.text("settings.unreadable.title"), text: appearance.text("settings.unreadable.body"))
        default:
            EmptyView()
        }
    }

    static func question(_ inlet: Inlet, context: SettingsContext, appearance: Appearance) -> String {
        let name = inlet.account.isEmpty ? appearance.string(inlet.title) : inlet.account
        return [appearance.format("settings.disconnect.ask", name), waiting([inlet.id], context: context, appearance: appearance)]
            .compactMap { $0 }.joined(separator: " ")
    }

    static func waiting(_ inlets: [Inlet.ID], context: SettingsContext, appearance: Appearance) -> String? {
        let count = inlets.reduce(0) { $0 + context.inbox.unsent($1) }
        let local = inlets.contains(where: context.inbox.inboxOnly) ? appearance.string("settings.disconnect.local") : nil
        let unsent = count == 0 ? nil : count == 1 ? appearance.string("settings.disconnect.waiting.one")
            : appearance.format("settings.disconnect.waiting.other", Format.number(count))
        let text = [local, unsent].compactMap { $0 }.joined(separator: " ")
        return text.isEmpty ? nil : text
    }
}

struct MailAccountSetupCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var known: Set<Inlet.ID> = []

    private var flow: AccountFlow { context.flow }

    private var id: String { SettingsSection.newMailAccount.rawValue }

    private var reading: IntegrationReading? { context.readings.first { $0.info.listsAccounts } }

    var body: some View {
        VStack(spacing: 0) {
            if let reading {
                if let offer = flow.form, flow.actedOn == id, reading.info.providers.contains(offer.provider) {
                    AddEditor(flow: flow, offers: reading.offers, offer: offer, added: added, cancelled: cancelled)
                } else {
                    if flow.actedOn == id { MailAccountProgress(flow: flow, checked: false) }
                    FieldRow(label: Text(verbatim: ""), line: false) {
                        TextButton(label: appearance.text("settings.accounts.add"), kind: .accent, disabled: flow.busy || reading.offers.isEmpty) {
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

    private func open(_ reading: IntegrationReading) {
        flow.claim(id)
        flow.open(reading.offers)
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

private struct MailAccountProgress: View {
    @Environment(\.appearance) private var appearance
    let flow: AccountFlow
    let checked: Bool

    var body: some View {
        if flow.busy {
            BlockNotice(kind: .warning, title: appearance.text("settings.link.connecting")) {
                if flow.canCancel {
                    TextButton(label: appearance.text("text.common.cancel"), kind: .plain) { flow.cancel() }
                }
            }
        } else if let failure = flow.failure {
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title", failure.line(appearance))))
                .help(failure.detail ?? "")
        } else if checked {
            BlockNotice(kind: .success, title: appearance.text("settings.check.ok.title"))
        }
    }
}
