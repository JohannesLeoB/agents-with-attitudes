import Chrome
import Core
import Design
import Hub
import SwiftUI

enum ConnectorWords {
    static func label(_ state: LinkState, share: Double?, appearance: Appearance) -> String {
        guard state == .working, let share else { return appearance.string(state.key) }
        return appearance.format("settings.link.working.share", share.formatted(.percent.precision(.fractionLength(0)).locale(appearance.locale)))
    }

    static func share(_ note: LinkNote?) -> Double? {
        guard case .working(_, let done, let total) = note, total > 0 else { return nil }
        return Double(done) / Double(total)
    }

    static func supplies(_ capabilities: [Capability], appearance: Appearance) -> String {
        capabilities.map { appearance.string($0.key) }.joined(separator: ", ")
    }
}

struct LinkFace {
    var state: LinkState
    var share: Double?
    var line: Text?
    var reason: String?
    var body: Text?
    var fixKey: String?
    var fix: (() -> Void)?
}

struct LinkStateRows: View {
    @Environment(\.appearance) private var appearance
    let face: LinkFace
    var busy = false

    var body: some View {
        FieldRow(label: appearance.text("settings.row.state"), sub: face.line) {
            ConnectionStatus(state: face.state.connection,
                             label: Text(verbatim: ConnectorWords.label(face.state, share: face.share, appearance: appearance)))
        }
        switch face.state {
        case .failed:
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format("settings.failed.title",
                                                                                face.reason ?? appearance.string(SettingsState.noResponseKey))),
                        text: face.body) { fixButton }
        case .unreadable:
            BlockNotice(kind: .failure, title: appearance.text("settings.unreadable.title"), text: appearance.text("settings.unreadable.body")) {
                fixButton
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var fixButton: some View {
        if let fix = face.fix, let key = face.fixKey {
            TextButton(label: appearance.text(key), kind: .accent, disabled: busy) { fix() }
        }
    }
}

struct SupplyRow: Identifiable {
    let id: String
    let label: Text
    let sub: Text?
    var on = true
    var switchable = false
    var cadence: CadenceChoice?
    var cadences: [CadenceChoice] = []
    var fixed: Text?
    var running = false
    var turn: (Bool) -> Void = { _ in }
    var pick: (CadenceChoice) -> Void = { _ in }
    var syncNow: (() -> Void)?
}

struct SupplyBlock: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.narrowCard) private var narrow
    let rows: [SupplyRow]

    var body: some View {
        if !rows.isEmpty {
            BlockHead(key: "settings.socket.head")
            ForEach(rows) { row in
                FieldRow(label: row.label, sub: row.sub) {
                    if row.on, let cadence = row.cadence {
                        ChoiceButton(label: appearance.text(cadence.key)) { entries(row, current: cadence) }
                        if !narrow, let syncNow = row.syncNow {
                            TextButton(label: appearance.text(row.running ? "settings.link.working" : "settings.sync.now"), disabled: row.running) {
                                syncNow()
                            }
                        }
                    } else if row.on, let fixed = row.fixed {
                        ValueText(text: fixed)
                    }
                    if row.switchable {
                        ToggleSwitch(isOn: Binding(get: { row.on }, set: { row.turn($0) }), labelKey: "settings.socket.toggle")
                    }
                }
            }
        }
    }

    private func entries(_ row: SupplyRow, current: CadenceChoice) -> [MenuEntry] {
        var entries: [MenuEntry] = row.cadences.map { choice in
            .row(MenuItem(id: choice.rawValue, label: appearance.text(choice.key),
                          checked: choice == current) { row.pick(choice) })
        }
        if narrow, let syncNow = row.syncNow {
            entries.append(.separator(id: row.id + ".separator"))
            entries.append(.row(MenuItem(id: row.id + ".now", label: appearance.text(row.running ? "settings.link.working" : "settings.sync.now")) {
                if !row.running { syncNow() }
            }))
        }
        return entries
    }
}

struct ConnectorUse: Identifiable {
    let id: String
    let title: String
    var detail: String?
    let go: () -> Void
}

struct UsedByBlock: View {
    @Environment(\.appearance) private var appearance
    let uses: [ConnectorUse]

    var body: some View {
        if !uses.isEmpty {
            BlockHead(key: "settings.connector.usedBy")
            ForEach(Array(uses.enumerated()), id: \.element.id) { index, use in
                FieldRow(label: Text(verbatim: use.title), sub: use.detail.map { Text(verbatim: $0) }, line: index < uses.count - 1) {
                    TextButton(label: appearance.text("settings.connector.usedBy.go"), kind: .neutral) { use.go() }
                }
            }
        }
    }

    static func affected(_ uses: [ConnectorUse], appearance: Appearance) -> String? {
        guard !uses.isEmpty else { return nil }
        let names = uses.map { use in use.detail.map { use.title + " (" + $0 + ")" } ?? use.title }
        return appearance.format("settings.connector.usedBy.affected", names.joined(separator: ", "))
    }
}

struct DisconnectNotice: View {
    @Environment(\.appearance) private var appearance
    let name: String
    var extra: String?
    let uses: [ConnectorUse]
    var key = "settings.disconnect.text"

    var body: some View {
        let parts = [appearance.format(key, name), UsedByBlock.affected(uses, appearance: appearance), extra]
        BlockNotice(kind: .warning, title: Text(verbatim: parts.compactMap { $0 }.joined(separator: " ")))
    }
}
