import Assistant
import Chrome
import Core
import Design
import Google
import Hub
import Mail
import Project
import Shell
import Stash
import SwiftUI

@MainActor
struct SettingsPane: Pane {
    let context: SettingsContext

    var badge: Int { IntegrationReadEngine.failedCount(context.readings) }

    func ownsHead(_ lane: LaneKind) -> Bool { lane != .leading }

    func title(_ lane: LaneKind) -> PaneTitle? {
        lane == .center ? .key(context.state.group.key) : nil
    }

    func name(_ lane: LaneKind) -> PaneTitle? {
        lane == .center ? .key(context.state.group.key) : nil
    }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(SettingsMarkList(context: context, lane: lane, height: height))
    }

    func content(_ lane: LaneKind) -> AnyView {
        AnyView(SettingsLane(context: context, lane: lane))
    }

    var opened: Int { context.state.opened }

    var toast: AnyView? { AnyView(SettingsToast(state: context.state)) }
}

extension SettingsPane {
    static func make(assembly: Assembly, desk: DeskState, areas: AreaBoard) -> SettingsPane {
        let inbox = assembly.inbox
        let flow = AccountFlow(setup: assembly.connections.setup, added: { await inbox.selectAccount($0) })
        return SettingsPane(context: SettingsContext(
            state: assembly.settings, catalog: assembly.catalog, setup: assembly.connections.setup, rules: assembly.connections.rules,
            keychain: assembly.keychain, flow: flow, privacy: AssistantPrivacy(store: assembly.privacyStore), inbox: inbox, desk: desk,
            conversation: assembly.conversation, center: CenterChoice(), access: assembly.connections.access,
            roots: assembly.roots, areas: areas, folders: assembly.folders, form: assembly.form,
            clearCache: { assembly.reshelve() }))
    }
}

struct SettingsLane: View {
    let context: SettingsContext
    let lane: LaneKind

    var body: some View {
        Group {
            switch lane {
            case .leading: GroupList(context: context)
            case .center: SettingsCenter(context: context)
            case .trailing: SettingsStack(context: context)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct GroupList: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext

    var body: some View {
        let bad = IntegrationReadEngine.badCount(context.readings)
        ScrollView {
            VStack(spacing: 0) {
                ForEach(SettingsGroup.allCases, id: \.self) { group in
                    let selected = context.state.group == group
                    let count = group == .connections ? bad : 0
                    LaneRow(glyph: Icon(rawValue: group.symbol) ?? .system, label: appearance.text(group.key), selected: selected,
                            count: count > 0 ? String(count) : nil, countTone: selected ? \.onInverseSecondary : \.signal) {
                        context.choose(group)
                    }
                }
            }
            .padding(Raster.listInset)
        }
        .scrollIndicators(.never)
        .scrollEdge()
    }
}

struct SettingsMarkList: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let lane: LaneKind
    let height: Double

    private var state: SettingsState { context.state }

    var body: some View {
        let readings = context.readings
        let failed = Set(readings.filter { $0.state == .failed }.map(\.info.id))
        LaneRail(marks: items(readings: readings, failed: failed))
    }

    private func face(_ id: String, _ readings: [IntegrationReading]) -> SettingsFace {
        SettingsFace(id: id, context: context, readings: readings, appearance: appearance)
    }

    private func items(readings: [IntegrationReading], failed: Set<String>) -> [RailMark] {
        switch lane {
        case .leading:
            return SettingsGroup.allCases.map { group in
                RailMark(id: "group." + group.rawValue, face: .icon(Icon(rawValue: group.symbol) ?? .system),
                              help: appearance.text(group.key), selected: state.group == group, dot: false) { context.choose(group) }
            }
        case .center:
            let entries = context.entryIDs(readings)
            let room = max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
            return entries.prefix(room).map { id in
                let item = face(id, readings)
                return RailMark(id: "entry." + id, face: .text(item.mark), help: Text(verbatim: item.title), selected: state.front == id,
                                     dot: failed.contains(id)) { state.open(id) }
            }
        case .trailing:
            return state.front.map { id in
                let item = face(id, readings)
                return [RailMark(id: "card." + id, face: .text(item.mark), help: Text(verbatim: item.title), selected: false,
                                      dot: false) { state.open(id) }]
            } ?? []
        }
    }
}

@MainActor
struct SettingsContext {
    let state: SettingsState
    let catalog: IntegrationCatalogStore
    let setup: any SetupPort
    let rules: any RulesPort
    let keychain: any KeychainPort
    let flow: AccountFlow
    let privacy: AssistantPrivacy
    let inbox: InboxState
    let desk: DeskState
    let conversation: ChatState
    let center: CenterChoice
    let access: any AccessPort
    let roots: DriveRootStore
    let areas: AreaBoard
    let folders: FolderConnectorState
    let form: ProjectFormState
    let clearCache: () -> Void

    var readings: [IntegrationReading] { IntegrationReadEngine.readAll(catalog, setup: setup, rules: rules) }

    func entryIDs(_ readings: [IntegrationReading]) -> [String] {
        state.group == .connections
            ? readings.map(\.info.id) + [SettingsSection.projectFolder.rawValue, SettingsSection.keyInventory.rawValue]
            : state.group.sections.map(\.rawValue)
    }

    func choose(_ group: SettingsGroup) {
        let first = group == .connections
            ? (readings.first?.info.id ?? SettingsSection.keyInventory.rawValue)
            : group.sections.first?.rawValue
        state.select(group, showing: first)
    }

    func syncNow(_ inlet: Inlet.ID, _ capability: Capability) async -> SyncReport.Result {
        await rules.syncNow(inlet, capability).result
    }
}

enum SettingsKeys {
    static let failedUnknown = "settings.failed.unknown"
    static let valueEmpty = "settings.value.empty"
    static let menuCheck = "mail.menu.check"
}

struct SettingsToast: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    var body: some View {
        if let key = state.toast {
            ToastView(message: state.toastName.map { Text(verbatim: appearance.format(key, $0)) } ?? appearance.text(key),
                      undoLabel: state.toastRetry == nil ? nil : appearance.text("mail.list.failed.act"),
                      onUndo: state.toastRetry.map { retry in { state.dismissToast(); retry() } },
                      failed: state.toastFailed,
                      onDismiss: { state.dismissToast() })
                .id(state.toastSerial)
        }
    }
}

struct SettingsCommandHead: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    let readings: [IntegrationReading]
    let width: Double
    @Binding var disconnecting: String?

    private var state: SettingsState { context.state }

    private var reading: IntegrationReading? {
        state.front.flatMap { id in readings.first { $0.info.id == id } }
    }

    private var openLanes: Int {
        context.desk.widths.all.filter { $0 > context.desk.measure.laneFolded }.count
    }

    var body: some View {
        let reading = reading
        let asking = reading.map { disconnecting == $0.info.id } ?? false
        var main: [CommandSlot<SettingsCommand>] = []
        if let reading, !asking {
            if !reading.info.listsAccounts {
                main.append(CommandSlot(id: "connect", action: .connect, off: reading.state == .connecting))
            }
            if reading.state.canDisconnect {
                main.append(CommandSlot(id: "disconnect", action: .disconnect, signal: true))
            }
        }
        let tail = asking ? [CommandSlot<SettingsCommand>(id: "disconnectPill", action: .disconnect, kind: .pill, cost: ShellValues.commandConfirmCost)] : []
        let fold = openLanes > 1 && !asking ? [CommandSlot<SettingsCommand>(id: "fold", action: .fold)] : []
        let plan = CommandBarEngine.plan(main: main, tail: tail, fan: [], fold: fold, staticMore: false,
                                         width: width - LaneKind.trailing.headLeading - LaneKind.trailing.headTrailing)
        return CommandHead(plan: plan, moreHelp: appearance.string("settings.action.more"), glyph: glyph, help: help, perform: perform, more: more) {
            if let reading { pill(reading) }
        }
    }

    private func pill(_ reading: IntegrationReading) -> some View {
        let target = reading.leadAddress ?? appearance.string(reading.info.nameKey)
        let label = appearance.string("settings.action.disconnect")
        return ConfirmPill(question: Text(verbatim: appearance.format("settings.disconnect.ask", target)), yes: Text(verbatim: label),
                           no: appearance.text("text.common.cancel"), holdHint: Text(verbatim: appearance.format("settings.confirm.hold", label)),
                           startsAsking: true, showsProgress: false,
                           onYes: {
                               let removed = reading.removedOnDisconnect
                               disconnecting = nil
                               context.flow.claim(reading.info.id)
                               Task { await context.flow.remove(removed) }
                           }, onNo: { disconnecting = nil }) {
            Glyph(.unlink)
        }
    }

    private func glyph(_ command: SettingsCommand) -> Icon? {
        switch command {
        case .connect: .link
        case .disconnect: .unlink
        case .fold: .minus
        }
    }

    private func help(_ command: SettingsCommand) -> String {
        switch command {
        case .connect: appearance.string(reading?.asksReconnect == true ? "settings.action.reconnect" : "settings.action.connect")
        case .disconnect: appearance.string("settings.action.disconnect")
        case .fold: appearance.string("settings.action.foldColumn")
        }
    }

    private func perform(_ command: SettingsCommand) {
        switch command {
        case .connect: if let reading { context.flow.perform(reading.step, for: reading.info.id) }
        case .disconnect: disconnecting = reading?.info.id
        case .fold: context.desk.toggleFold(.trailing)
        }
    }

    private func more(_ commands: [SettingsCommand]) -> [MenuEntry] {
        commands.enumerated().map { index, command in
            .row(MenuItem(id: String(index), label: Text(verbatim: help(command))) { perform(command) })
        }
    }
}

enum SettingsCommand: Equatable, Sendable {
    case connect
    case disconnect
    case fold
}


extension IntegrationReading {
    var removedOnDisconnect: [Inlet.ID] {
        leadAddress != nil ? lead.map { [$0.id] } ?? [] : inlets.map(\.id)
    }
}

struct SettingsStack: View {
    let context: SettingsContext
    @State private var disconnecting: String?

    private var state: SettingsState { context.state }

    var body: some View {
        let readings = context.readings
        GeometryReader { proxy in
            VStack(spacing: 0) {
                SettingsCommandHead(context: context, readings: readings, width: proxy.size.width, disconnecting: $disconnecting)
                CardStack(order: state.front.map { [$0] } ?? [], overviewOpen: false) { id, depth in
                    SettingsCard(context: context, id: id, depth: depth, disconnecting: disconnecting == id)
                } overview: {
                    EmptyView()
                }
                .environment(\.narrowCard, proxy.size.width < Tokens.Size.breakpointNarrowCard)
            }
        }
        .onChange(of: state.front) { disconnecting = nil }
    }
}
