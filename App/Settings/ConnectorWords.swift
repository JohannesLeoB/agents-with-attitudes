import Chrome
import Core
import Design
import Hub
import SwiftUI

enum ConnectorWords {
    static let group = "settings.group.connections"
    static let state = "settings.row.state"
    static let connect = "settings.action.connect"
    static let check = "text.settings.action.check"
    static let reconnect = "settings.action.reconnect"
    static let reenter = "settings.action.reenter"
    static let disconnect = "settings.action.disconnect"
    static let folderConnect = "settings.projectFolder.choose"
    static let folderDisconnect = "settings.projectFolder.forget"
    static let toConnection = "settings.mailbox.connection"
    static let checked = "settings.check.ok.title"
    static let supplies = "settings.socket.head"
    static let supplyOff = "settings.socket.off"
    static let supplyAsked = "settings.socket.asked"
    static let supplyKeyed = "settings.socket.keyed"
    static let supplySwitchOff = "settings.socket.switchOff"
    static let supplyOffAsk = "settings.socket.offAsk"
    static let supplyOffText = "settings.socket.offText"
    static let supplyAsksPermission = "settings.socket.permission"
    static let supplyLastOn = "settings.socket.lastOn"
    static let supplyToggle = "settings.socket.toggle"
    static let usedBy = "settings.connector.usedBy"
    static let usedByGo = "settings.connector.usedBy.go"
    static let usedByAffected = "settings.connector.usedBy.affected"
    static let toolsOne = "settings.connector.tools.one"
    static let toolsOther = "settings.connector.tools.other"
    static let syncNow = "settings.sync.now"
    static let syncLast = "settings.sync.last"
    static let syncLastOK = "settings.sync.lastOK"
    static let syncLastFailed = "settings.sync.lastFailed"
    static let syncNever = "settings.sync.never"
    static let syncing = "settings.link.working"
    static let syncingShare = "settings.link.working.share"
    static let failedTitle = "settings.failed.title"
    static let unreadableTitle = "settings.unreadable.title"
    static let unreadableBody = "settings.unreadable.body"
    static let disconnectText = "settings.disconnect.text"
    static let disconnectAsk = "settings.disconnect.ask"

    static func label(_ state: LinkState, share: Double?, appearance: Appearance) -> String {
        guard state == .working, let share else { return appearance.string(state.key) }
        return appearance.format(syncingShare, share.formatted(.percent.precision(.fractionLength(0)).locale(appearance.locale)))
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
        FieldRow(label: appearance.text(ConnectorWords.state), sub: face.line) {
            ConnectionStatus(state: face.state.connection,
                             label: Text(verbatim: ConnectorWords.label(face.state, share: face.share, appearance: appearance)))
        }
        switch face.state {
        case .failed:
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format(ConnectorWords.failedTitle,
                                                                                face.reason ?? appearance.string(SettingsKeys.failedUnknown))),
                        text: face.body) { fixButton }
        case .unreadable:
            BlockNotice(kind: .failure, title: appearance.text(ConnectorWords.unreadableTitle), text: appearance.text(ConnectorWords.unreadableBody)) {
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
            BlockHead(key: ConnectorWords.supplies)
            ForEach(rows) { row in
                FieldRow(label: row.label, sub: row.sub) {
                    if row.on, let cadence = row.cadence {
                        ChoiceButton(label: appearance.text(cadence.key)) { entries(row, current: cadence) }
                        if !narrow, let syncNow = row.syncNow {
                            TextButton(label: appearance.text(row.running ? ConnectorWords.syncing : ConnectorWords.syncNow), disabled: row.running) {
                                syncNow()
                            }
                        }
                    } else if row.on, let fixed = row.fixed {
                        SettingsValue(text: fixed)
                    }
                    if row.switchable {
                        ToggleSwitch(isOn: Binding(get: { row.on }, set: { row.turn($0) }), labelKey: ConnectorWords.supplyToggle)
                    }
                }
            }
        }
    }

    private func entries(_ row: SupplyRow, current: CadenceChoice) -> [MenuEntry] {
        var entries: [MenuEntry] = row.cadences.map { choice in
            .row(MenuItem(id: choice.rawValue, label: appearance.text(choice.key),
                          check: choice == current ? appearance.text(SettingsKeys.menuCheck) : nil) { row.pick(choice) })
        }
        if narrow, let syncNow = row.syncNow {
            entries.append(.separator(id: row.id + ".separator"))
            entries.append(.row(MenuItem(id: row.id + ".now", label: appearance.text(row.running ? ConnectorWords.syncing : ConnectorWords.syncNow)) {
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
            BlockHead(key: ConnectorWords.usedBy)
            ForEach(Array(uses.enumerated()), id: \.element.id) { index, use in
                FieldRow(label: Text(verbatim: use.title), sub: use.detail.map { Text(verbatim: $0) }, line: index < uses.count - 1) {
                    TextButton(label: appearance.text(ConnectorWords.usedByGo), kind: .neutral) { use.go() }
                }
            }
        }
    }

    static func affected(_ uses: [ConnectorUse], appearance: Appearance) -> String? {
        guard !uses.isEmpty else { return nil }
        let names = uses.map { use in use.detail.map { use.title + " (" + $0 + ")" } ?? use.title }
        return appearance.format(ConnectorWords.usedByAffected, names.joined(separator: ", "))
    }
}

struct DisconnectNotice: View {
    @Environment(\.appearance) private var appearance
    let name: String
    var extra: String?
    let uses: [ConnectorUse]
    var key = ConnectorWords.disconnectText

    var body: some View {
        let parts = [appearance.format(key, name), UsedByBlock.affected(uses, appearance: appearance), extra]
        BlockNotice(kind: .warning, title: Text(verbatim: parts.compactMap { $0 }.joined(separator: " ")))
    }
}
