import Assistant
import Chrome
import Core
import Design
import Foundation
import Google
import Hub
import Mail
import SwiftUI

struct ConnectorCard: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let info: ConnectorInfo
    var disconnecting = false
    @State private var held = ConnectorValues.none

    private var flow: AccountFlow { context.flow }

    private var reading: ConnectorReading {
        ConnectorReadEngine.read(info, setup: context.setup, rules: context.rules)
    }

    private var name: String { appearance.string(info.nameKey) }

    var body: some View {
        let reading = reading
        VStack(spacing: 0) {
            BlockNote(text: appearance.text(info.useKey))
            progress
            FieldRow(label: appearance.text("settings.row.state"), sub: note(reading.note)) {
                ConnectionStatus(state: reading.state.connection, label: appearance.text(reading.state.key))
            }
            notices(reading)
            if disconnecting { disconnectNotice(reading) }
            FieldRow(label: appearance.text("settings.row.access")) {
                SettingsValue(text: Text(verbatim: access))
            }
            if !info.hosts.isEmpty {
                FieldRow(label: appearance.text("settings.row.hosts"), sub: Text(verbatim: info.hosts.joined(separator: " \u{00B7} "))) {
                    EmptyView()
                }
            }
            if let socket = flow.form, !info.listsAccounts, info.providers.contains(socket.provider) {
                AddEditor(flow: flow, sockets: reading.sockets, socket: socket)
            } else {
                ForEach(info.fields, id: \.id) { field in
                    if field.id == "model", reading.state != .notConnected, let connector = reading.lead {
                        modelRow(field, connector: connector, reading: reading)
                    } else {
                        let value = value(of: field, reading)
                        FieldRow(label: appearance.text(info.fieldKey(field))) {
                            SettingsValue(text: value.text, tone: value.tone, compact: field.secret)
                        }
                    }
                }
            }
            if info.id == "claude", reading.state != .notConnected, let usage = context.conversation.usage {
                UsageBlock(usage: usage)
            }
            if reading.state != .notConnected {
                SyncBlock(context: context, info: info, areas: reading.areas, state: reading.state, hint: reading.hint)
            }
        }
        .task(id: reading.connectors.map(\.id).joined() + reading.state.rawValue) {
            held = ConnectorReadEngine.values(of: reading, keychain: context.keychain)
        }
    }

    private func modelRow(_ field: ConnectorField, connector: Connector, reading: ConnectorReading) -> some View {
        let choice = context.conversation.models
        let list = choice?.models ?? []
        let current = list.first { $0.id == held.text[field.id] }
        let standard = choice?.standard.map { appearance.format("settings.model.standard", $0.name) }
            ?? appearance.string("settings.value.default")
        let check = appearance.text(SettingsKeys.menuCheck)
        func pick(_ id: String?) {
            let slot = KeySlot(connector: connector.id, name: field.id)
            do {
                if let id { try context.keychain.put(id, at: slot) } else { try context.keychain.delete(slot) }
            } catch {
                context.state.notify(SettingsKeys.failedUnknown, failed: true)
            }
            held = ConnectorReadEngine.values(of: reading, keychain: context.keychain)
        }
        return FieldRow(label: appearance.text(info.fieldKey(field)),
                           sub: choice?.failed == true ? appearance.text("settings.model.unlisted") : nil) {
            ChoiceButton(label: Text(verbatim: current?.name ?? standard)) {
                [.row(MenuItem(id: "", label: Text(verbatim: standard), check: current == nil ? check : nil) { pick(nil) })]
                    + list.map { model in
                        .row(MenuItem(id: model.id, label: Text(verbatim: model.name), check: model == current ? check : nil) {
                            pick(model.id)
                        })
                    }
            }
        }
        .task(id: connector.id) { await choice?.load() }
    }

    private func value(of field: ConnectorField, _ reading: ConnectorReading) -> (text: Text, tone: KeyPath<Colors, ColorValue>) {
        guard reading.state != .notConnected else { return (appearance.text(SettingsKeys.valueEmpty), \.inkTertiary) }
        if field.secret {
            guard reading.heldSlots.contains(field.id) else { return (appearance.text(SettingsKeys.valueEmpty), \.inkTertiary) }
            return (appearance.text("settings.value.masked"), \.inkSecondary)
        }
        if let text = held.text[field.id] { return (Text(verbatim: text), \.inkSecondary) }
        if reading.heldSlots.contains(field.id) { return (Text(verbatim: ""), \.inkSecondary) }
        if let key = field.fallbackKey { return (appearance.text(key), \.inkSecondary) }
        return (appearance.text(SettingsKeys.valueEmpty), \.inkTertiary)
    }

    private var access: String {
        appearance.format(info.companyOwned ? "settings.access.company" : "settings.access.personal", appearance.string(info.access.key))
    }

    private func note(_ note: LinkNote?) -> Text? {
        switch note {
        case .checked(let date): Text(verbatim: appearance.format("settings.note.checked", SettingsDates.relative(date, appearance: appearance)))
        case .signingIn: appearance.text("settings.note.signingIn")
        case .working(let areaKey, let done, let total):
            Text(verbatim: appearance.format("settings.note.working", appearance.string(areaKey),
                                             done.formatted(.number.locale(appearance.locale)),
                                             total.formatted(.number.locale(appearance.locale))))
        case .failed(let at, let lastOK):
            switch (at, lastOK) {
            case (let at?, let ok?):
                Text(verbatim: appearance.format("settings.note.failed", SettingsDates.relative(at, appearance: appearance), SettingsDates.day(ok, appearance: appearance)))
            case (let at?, nil):
                Text(verbatim: appearance.format("settings.note.failedOnly", SettingsDates.relative(at, appearance: appearance)))
            default: nil
            }
        case nil: nil
        }
    }

    @ViewBuilder
    private var progress: some View {
        if flow.actedOn == info.id, flow.form == nil {
            if flow.busy {
                BlockNotice(kind: .warning, title: appearance.text("settings.link.connecting")) {
                    if flow.canCancel {
                        TextButton(label: appearance.text("text.common.cancel"), kind: .plain) { flow.cancel() }
                    }
                }
            } else if let failure = flow.failure {
                BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title", failure.line(appearance))))
                    .help(failure.detail ?? "")
            } else if let checked = flow.checked, reading.connectors.contains(where: { $0.id == checked }) {
                BlockNotice(kind: .success, title: appearance.text("settings.check.ok.title"))
            }
        }
    }

    @ViewBuilder
    private func notices(_ reading: ConnectorReading) -> some View {
        switch reading.state {
        case .failed:
            BlockNotice(
                kind: .failure,
                title: Text(verbatim: appearance.format("settings.failed.title", reason(reading.hint))),
                text: info.id == "claude" ? appearance.text("settings.failed.body") : nil
            ) {
                TextButton(label: appearance.text("settings.action.reconnect"), kind: .accent, disabled: flow.busy) { perform(reading.step) }
            }
        case .unreadable:
            BlockNotice(kind: .failure, title: appearance.text("settings.unreadable.title"), text: appearance.text("settings.unreadable.body")) {
                TextButton(label: appearance.text("settings.action.reenter"), disabled: flow.busy) { perform(reading.step) }
            }
        default:
            EmptyView()
        }
    }

    private func disconnectNotice(_ reading: ConnectorReading) -> some View {
        let target = reading.leadAddress ?? name
        let text = appearance.format("settings.disconnect.text", target)
        let waiting = MailAccountCard.waiting(reading.removedOnDisconnect, context: context, appearance: appearance)
        return BlockNotice(kind: .warning, title: Text(verbatim: waiting.map { text + " " + $0 } ?? text))
    }

    private func reason(_ hint: Hint?) -> String {
        SyncBlock.reason(hint, appearance: appearance)
    }

    private func perform(_ step: ConnectorStep) {
        flow.perform(step, for: info.id)
    }
}

struct SyncBlock: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.narrowCard) private var narrow
    let context: SettingsContext
    let info: ConnectorInfo
    let areas: [AreaReading]
    let state: LinkState
    let hint: Hint?

    var body: some View {
        if !areas.isEmpty {
            BlockHead(key: "settings.sync.head")
            ForEach(areas) { area in
                let shared = Set(areas.map(\.connector)).count > 1
                FieldRow(label: areaLabel(area, shared: shared), sub: sync(area), labelFit: shared && !area.account.isEmpty ? .middle : .wrap) {
                    ChoiceButton(label: appearance.text(area.choice.key)) {
                        var entries: [MenuEntry] = CadenceChoice.offered(for: area.capability).map { choice in
                            .row(MenuItem(id: choice.rawValue, label: appearance.text(choice.key),
                                          check: choice == area.choice ? appearance.text(SettingsKeys.menuCheck) : nil) {
                                context.rules.setCadence(area.connector, area.capability, choice.cadence)
                            })
                        }
                        if narrow {
                            entries.append(.separator(id: "sync.separator"))
                            entries.append(.row(MenuItem(id: "sync.now", label: appearance.text(area.running ? "settings.link.working" : "settings.sync.now")) {
                                syncNow(area)
                            }))
                        }
                        return entries
                    }
                    if !narrow {
                        TextButton(label: appearance.text(area.running ? "settings.link.working" : "settings.sync.now"), disabled: area.running) {
                            syncNow(area)
                        }
                    }
                }
            }
        }
    }

    static func reason(_ hint: Hint?, appearance: Appearance) -> String {
        guard let hint else { return appearance.string(SettingsKeys.failedUnknown) }
        var text = appearance.string(hint.text)
        if let status = hint.original?.status { text += " (\(status))" }
        return text
    }

    private func areaLabel(_ area: AreaReading, shared: Bool) -> Text {
        let name = appearance.string(info.areaKey(area.area))
        guard shared, !area.account.isEmpty else { return Text(verbatim: name) }
        return Text(verbatim: appearance.format("settings.area.account", name, area.account))
    }

    private func syncNow(_ area: AreaReading) {
        guard !area.running else { return }
        Task {
            if case .failed = await context.syncNow(area.connector, area.capability) { context.state.notify("settings.toast.syncFailed") }
        }
    }

    private func sync(_ area: AreaReading) -> Text {
        if area.running { return appearance.text("settings.link.working") }
        guard let last = area.lastSync else { return appearance.text("settings.sync.never") }
        let when = SettingsDates.relative(last, appearance: appearance)
        switch state {
        case .failed: return Text(verbatim: appearance.format("settings.sync.lastFailed", Self.reason(hint, appearance: appearance), when))
        case .connected: return Text(verbatim: appearance.format("settings.sync.lastOK", when))
        default: return Text(verbatim: appearance.format("settings.sync.last", when))
        }
    }
}

enum SettingsDates {
    static func relative(_ date: Date, appearance: Appearance, now: Date = Date()) -> String {
        let span = DateInterval(start: min(date, now), end: max(date, now))
        if Calendar.current.dateComponents([.minute], from: span.start, to: span.end).minute == 0 {
            return appearance.string("settings.date.justNow")
        }
        if date > now { return day(date, appearance: appearance, now: now) }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = appearance.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func day(_ date: Date, appearance: Appearance, now: Date = Date()) -> String {
        Format.day(date, locale: appearance.locale, now: now)
    }
}

extension Hint {
    func line(_ appearance: Appearance) -> String {
        appearance.string(text)
    }
}

struct UsageBlock: View {
    @Environment(\.appearance) private var appearance
    let usage: UsageState

    var body: some View {
        BlockHead(key: "settings.usage.head")
            .task { usage.refresh() }
        FieldRow(label: tokensLabel) {
            if usage.totals.calls > 0 {
                SettingsValue(text: Text(verbatim: appearance.format(
                    "settings.usage.tokens.value", scaled(usage.totals.input), scaled(usage.totals.output))))
            } else {
                SettingsValue(text: appearance.text("settings.usage.tokens.empty"), tone: \.inkTertiary)
            }
        }
        FieldRow(label: appearance.text("settings.usage.price.input")) {
            ValueField(text: Binding(get: { usage.inputPrice }, set: { usage.setPrice($0, for: .input) }),
                       labelKey: "settings.usage.price.input", prompt: appearance.text(SettingsKeys.valueEmpty), fit: .whole)
        }
        FieldRow(label: appearance.text("settings.usage.price.output")) {
            ValueField(text: Binding(get: { usage.outputPrice }, set: { usage.setPrice($0, for: .output) }),
                       labelKey: "settings.usage.price.output", prompt: appearance.text(SettingsKeys.valueEmpty), fit: .whole)
        }
        if let estimate = usage.estimate {
            FieldRow(label: appearance.text("settings.usage.estimate"), line: false) {
                SettingsValue(text: Text(verbatim: appearance.format("settings.usage.estimate.value", UsageEngine.money(estimate))))
            }
        } else {
            BlockNote(text: appearance.text("settings.usage.prices.missing"))
        }
    }

    private var tokensLabel: Text {
        guard let since = usage.totals.since, let days = usage.days else { return appearance.text("settings.usage.tokens.none") }
        let span = appearance.format(days == 1 ? "settings.usage.day.one" : "settings.usage.day.other", String(days))
        return Text(verbatim: appearance.format("settings.usage.tokens", SettingsDates.day(since, appearance: appearance), span))
    }

    private func scaled(_ tokens: Int) -> String {
        let value = UsageEngine.scaled(tokens)
        return appearance.format(value.millions ? "settings.usage.million" : "settings.usage.thousand", value.amount)
    }
}
