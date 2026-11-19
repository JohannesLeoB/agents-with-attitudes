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
        ConnectorReadEngine.read(info, setup: context.setup, rules: context.rules, wanted: flow.wanted[info.id])
    }

    private var name: String { appearance.string(info.nameKey) }

    var body: some View {
        let reading = reading
        let uses = context.uses(reading, connector: reading.lead, appearance: appearance)
        VStack(spacing: 0) {
            progress(reading)
            LinkStateRows(face: context.face(reading, appearance: appearance), busy: flow.busy)
            if disconnecting { disconnectNotice(reading, uses: uses) }
            context.switchOffNotice(reading, appearance: appearance)
            FieldRow(label: appearance.text("settings.row.access")) {
                SettingsValue(text: Text(verbatim: access))
            }
            if !info.hosts.isEmpty {
                FieldRow(label: appearance.text("settings.row.hosts"), sub: Text(verbatim: info.hosts.joined(separator: " \u{00B7} "))) {
                    EmptyView()
                }
            }
            if let socket = flow.form, !info.listsAccounts, info.providers.contains(socket.provider) {
                AddEditor(flow: flow, sockets: [socket], socket: socket)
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
            if info.id == ClaudeCredential.provider, reading.state != .notConnected {
                UsageBlock(usage: context.usage)
            }
            SupplyBlock(rows: context.supplyRows(reading, appearance: appearance))
            UsedByBlock(uses: uses)
        }
        .task(id: reading.connectors.map(\.id).joined() + reading.state.rawValue) {
            held = ConnectorReadEngine.values(of: reading, keychain: context.keychain)
        }
    }

    private func modelRow(_ field: ConnectorField, connector: Connector, reading: ConnectorReading) -> some View {
        let choice = context.models
        let list = choice.models
        let current = list.first { $0.id == held.text[field.id] }
        let standard = choice.standard.map { appearance.format("settings.model.standard", $0.name) }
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
                           sub: choice.failed ? appearance.text("settings.model.unlisted") : nil) {
            ChoiceButton(label: Text(verbatim: current?.name ?? standard)) {
                [.row(MenuItem(id: "", label: Text(verbatim: standard), check: current == nil ? check : nil) { pick(nil) })]
                    + list.map { model in
                        .row(MenuItem(id: model.id, label: Text(verbatim: model.name), check: model == current ? check : nil) {
                            pick(model.id)
                        })
                    }
            }
        }
        .task(id: connector.id) { await choice.load() }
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

    @ViewBuilder
    private func progress(_ reading: ConnectorReading) -> some View {
        if flow.actedOn == info.id, flow.form == nil {
            ConnectorProgress(flow: flow, checked: reading.connectors.contains { $0.id == flow.checked })
        }
    }

    private func disconnectNotice(_ reading: ConnectorReading, uses: [ConnectorUse]) -> some View {
        DisconnectNotice(name: reading.leadAddress ?? name,
                         extra: MailAccountCard.waiting(reading.removedOnDisconnect, context: context, appearance: appearance), uses: uses)
    }
}

struct ConnectorProgress: View {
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
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format(ConnectorWords.failedTitle, failure.line(appearance))))
                .help(failure.detail ?? "")
        } else if checked {
            BlockNotice(kind: .success, title: appearance.text(ConnectorWords.checked))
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
                SettingsValue(text: Text(verbatim: appearance.format("settings.usage.estimate.value", Format.amount(estimate, digits: 2, locale: appearance.locale))))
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
        return appearance.format(value.millions ? "settings.usage.million" : "settings.usage.thousand",
                                 Format.amount(value.amount, digits: value.millions ? 1 : 0, locale: appearance.locale))
    }
}
