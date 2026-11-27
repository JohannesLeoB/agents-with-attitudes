import Assistant
import Chrome
import Core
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

    var badge: Int { context.total(context.readings) }

    func ownsHead(_ lane: LaneKind) -> Bool { lane != .leading }

    func undo() -> Bool {
        guard let undo = context.state.toastUndo else { return false }
        context.state.dismissToast()
        undo()
        return true
    }

    func title(_ lane: LaneKind) -> PaneTitle? {
        lane == .center ? context.groupTitle : nil
    }

    func name(_ lane: LaneKind) -> PaneTitle? {
        lane == .center ? context.groupTitle : nil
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
    static func make(assembly: Assembly, desk: DeskState, areas: AreaBoard, lock: LockState, earthChanged: @escaping () -> Void) -> SettingsPane {
        let inbox = assembly.inbox
        let flow = AccountFlow(setup: assembly.connections.setup, added: { await inbox.selectAccount($0) })
        return SettingsPane(context: SettingsContext(
            state: assembly.settings, catalog: assembly.catalog, setup: assembly.connections.setup, rules: assembly.connections.rules,
            keychain: assembly.keychain, flow: flow, privacy: AssistantPrivacy(store: assembly.privacyStore), inbox: inbox, desk: desk,
            chat: assembly.chat, usage: assembly.usage, models: assembly.models, center: CenterChoice(), access: assembly.connections.access,
            roots: assembly.roots, areas: areas, folders: assembly.folders, form: assembly.form, lock: lock,
            account: AccountActions(exporter: ExportState(port: ExportStore(directory: assembly.directory, database: assembly.database),
                                                          contacts: { [inbox] in try? JSONEncoder().encode(inbox.contacts.items) })), earth: EarthPlace(changed: earthChanged), flows: DataFlowFeed(), tools: assembly.toolCounts, ask: SettingsAsk(),
            clearCache: { await assembly.clearArticles() }))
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
        let readings = context.readings
        ScrollView {
            VStack(spacing: 0) {
                ForEach(SettingsGroup.listed, id: \.self) { group in
                    let selected = context.state.group.listedAs == group
                    let count = context.count(of: group, readings)
                    LaneRow(glyph: Icon(rawValue: group.symbol) ?? .system, label: appearance.text(group.key), selected: selected,
                            count: count > 0 ? String(count) : nil, attention: true) {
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
        LaneRail(marks: items(readings: context.readings))
    }

    private func face(_ id: String, _ readings: [ConnectorReading]) -> SettingsFace {
        SettingsFace(id: id, context: context, readings: readings, appearance: appearance)
    }

    private func items(readings: [ConnectorReading]) -> [RailMark] {
        switch lane {
        case .leading:
            return SettingsGroup.listed.map { group in
                RailMark(id: "group." + group.id, face: .icon(Icon(rawValue: group.symbol) ?? .system),
                              help: appearance.text(group.key), selected: state.group.listedAs == group,
                              dot: context.count(of: group, readings) > 0) { context.choose(group) }
            }
        case .center:
            let entries = context.entryIDs(readings)
            let room = LaneRail.room(height: height)
            return entries.prefix(room).map { id in
                let item = face(id, readings)
                return RailMark(id: "entry." + id, face: item.mark, help: Text(verbatim: item.title), selected: state.front == id,
                                     dot: item.bad) { state.open(id) }
            }
        case .trailing:
            return state.front.map { id in
                let item = face(id, readings)
                return [RailMark(id: "card." + id, face: item.mark, help: Text(verbatim: item.title), selected: false,
                                      dot: false) { state.open(id) }]
            } ?? []
        }
    }
}

@MainActor
struct SettingsContext {
    let state: SettingsState
    let catalog: ConnectorCatalogStore
    let setup: any SetupPort
    let rules: any RulesPort
    let keychain: any KeychainPort
    let flow: AccountFlow
    let privacy: AssistantPrivacy
    let inbox: InboxState
    let desk: DeskState
    let chat: ChatState
    let usage: UsageState
    let models: ModelChoiceState
    let center: CenterChoice
    let access: any AccessPort
    let roots: DriveRootStore
    let areas: AreaBoard
    let folders: FolderConnectorState
    let form: ProjectFormState
    let lock: LockState
    let account: AccountActions
    let earth: EarthPlace
    let flows: DataFlowFeed
    let tools: ToolCounts
    let ask: SettingsAsk
    let clearCache: () async -> Void

    var readings: [ConnectorReading] { ConnectorReadEngine.readAll(catalog, setup: setup, rules: rules, wanted: flow.wanted) }

    func fail(_ error: any Error, _ appearance: Appearance) {
        state.fail(appearance.say(Phrase(error)))
    }

    func fail(_ error: any Error, log: String, connector: Connector.ID? = nil, _ appearance: Appearance) {
        Log.failure(log, detail: String(describing: error))
        let hint = failureHint(error, connector: connector)
        if hint.kind == .rejected { state.failed() } else { state.fail(appearance.string(hint.text)) }
    }

    func failureLine(_ error: any Error, log: String, connector: Connector.ID? = nil, _ appearance: Appearance) -> String {
        Log.failure(log, detail: String(describing: error))
        let hint = failureHint(error, connector: connector)
        return appearance.string(hint.kind == .rejected ? SettingsState.notDoneKey : hint.text)
    }

    private func failureHint(_ error: any Error, connector: Connector.ID?) -> Hint {
        HintEngine.hint(connector.map { access.classify(error, connector: $0) } ?? Classification.generic(error))
    }

    var entry: SettingsEntry? { state.front.flatMap(SettingsEntry.init(id:)) }

    var landing: SettingsEntry? {
        switch entry {
        case .area(let area):
            return areas.ids.contains(area) ? nil : areas.ids.first.map(SettingsEntry.area)
        case .dataset(let area, let dataset):
            guard let shelf = areas.shelves[area] else { return areas.ids.first.map(SettingsEntry.area) }
            return shelf.datasets.contains { $0.id == dataset } ? nil : shelf.datasets.first.map { .dataset(area: area, dataset: $0.id) }
        case .mailbox(let connector):
            return mailbox(connector, readings) == nil ? .section(.allMailboxes) : nil
        case .mailAccount(let connector):
            return mailAccounts(readings).contains { $0.id == connector } ? nil : connectionLanding(readings)
        case .service(let service):
            return catalog.info(service)?.listsAccounts == true ? connectionLanding(readings) : nil
        case .pack(let pack):
            return packs.contains { $0.id == pack } ? nil : .section(.companyData)
        case .form(let section):
            return form.form.sections.contains { $0.id == section } ? nil : .section(.formStarts)
        default:
            return nil
        }
    }

    var packs: [PackInfo] { areas.packs }

    var groupTitle: PaneTitle {
        guard case .stashArea(let area) = state.group else { return .key(state.group.key) }
        return areas.title(area).map(PaneTitle.verbatim) ?? .key(AreaCard.fallbackKey)
    }

    func entryIDs(_ readings: [ConnectorReading]) -> [String] {
        entryIDs(of: state.group, readings)
    }

    func entryIDs(of group: SettingsGroup, _ readings: [ConnectorReading]) -> [String] {
        blocks(of: group, readings).flatMap(\.ids)
    }

    func blocks(of group: SettingsGroup, _ readings: [ConnectorReading]) -> [SettingsBlock] {
        let sections = group.sections.filter { $0 != .lock || lock.available }.map(\.rawValue)
        switch group {
        case .connections:
            let services = readings.filter { !$0.info.listsAccounts }
            let personal = services.filter { !$0.info.companyOwned }.map { SettingsEntry.service($0.info.id).id }
            let company = services.filter(\.info.companyOwned).map { SettingsEntry.service($0.info.id).id }
            return [SettingsBlock(id: "personal", labelKey: "settings.service.group.personal", ids: personal + [SettingsSection.contacts.rawValue]),
                    SettingsBlock(id: "company", labelKey: "settings.service.group.company", ids: company),
                    SettingsBlock(id: "mailAccounts", labelKey: "settings.mailAccounts.head",
                                  ids: mailAccounts(readings).map { SettingsEntry.mailAccount($0.id).id })]
        case .company:
            let rows = packs.map { SettingsEntry.pack($0.id).id }
            return [SettingsBlock(id: "company", ids: sections)]
                + (rows.isEmpty ? [] : [SettingsBlock(id: "packs", labelKey: "settings.packs.head", detailKey: "settings.packs.detail", ids: rows)])
        case .mail:
            return [SettingsBlock(id: "mail", ids: sections),
                    SettingsBlock(id: "mailboxes", labelKey: "settings.mailboxes.head", ids: mailboxes(readings).map { SettingsEntry.mailbox($0.id).id })]
        case .projects:
            return [SettingsBlock(id: "folders", labelKey: "settings.projects.folders",
                                  ids: [SettingsSection.projectFolder, .folderScheme, .folderRoles].map(\.rawValue)),
                    SettingsBlock(id: "form", labelKey: "projects.form.form", detailKey: "settings.projects.form.detail",
                                  ids: [SettingsSection.formStarts, .formPhases, .formKinds, .formComplete].map(\.rawValue)
                                      + form.form.sections.map { SettingsEntry.form($0.id).id })]
        case .areas:
            return [SettingsBlock(id: "areas", ids: areas.ids.map { SettingsEntry.area($0).id })]
        case .stashArea(let area):
            return [SettingsBlock(id: group.id, ids: (areas.shelves[area]?.datasets ?? []).map { SettingsEntry.dataset(area: area, dataset: $0.id).id })]
        default:
            return [SettingsBlock(id: group.id, ids: sections)]
        }
    }

    func count(of group: SettingsGroup, _ readings: [ConnectorReading]) -> Int {
        let own = entryIDs(of: group, readings).filter { alerts($0, readings) }.count
        switch group {
        case .mail: return 0
        case .areas: return own + areas.ids.reduce(0) { $0 + count(of: .stashArea($1), readings) }
        default: return own
        }
    }

    func total(_ readings: [ConnectorReading]) -> Int {
        SettingsGroup.listed.reduce(0) { $0 + count(of: $1, readings) }
    }

    func alerts(_ id: String, _ readings: [ConnectorReading]) -> Bool {
        switch SettingsEntry(id: id) {
        case .service(let service):
            return readings.first { $0.info.id == service }?.state.isBad == true || failed(service)
        case .mailAccount(let connector):
            return mailAccounts(readings).first { $0.id == connector }.map { LinkState($0.state).isBad } == true || failed(id)
        case .mailbox(let connector):
            return mailbox(connector, readings).map { LinkState($0.state).isBad } ?? false
        case .section(.projectFolder): return folders.unreachable
        case .section(.folderRoles): return !folders.dangling.isEmpty
        case .area(let area): return areas.shelves[area] == nil
        case .dataset(let area, let dataset): return areas.shelves[area]?.alerting(dataset) ?? false
        case .pack(let pack): return !(packs.first { $0.id == pack }?.unreadable.isEmpty ?? true)
        default: return false
        }
    }

    private func failed(_ acted: String) -> Bool {
        flow.actedOn == acted && !flow.busy && flow.failure != nil
    }

    func mailboxes(_ readings: [ConnectorReading]) -> [Connector] {
        var seen = Set<Connector.ID>()
        return readings.flatMap(\.connectors).filter { $0.capabilities.contains(.mail) && seen.insert($0.id).inserted }
    }

    func mailbox(_ id: Connector.ID, _ readings: [ConnectorReading]) -> Connector? {
        mailboxes(readings).first { $0.id == id }
    }

    func mailAccounts(_ readings: [ConnectorReading]) -> [Connector] {
        readings.first { $0.info.listsAccounts }?.connectors ?? []
    }

    private func connectionLanding(_ readings: [ConnectorReading]) -> SettingsEntry {
        mailAccounts(readings).first.map { .mailAccount($0.id) }
            ?? entryIDs(of: .connections, readings).first.flatMap(SettingsEntry.init(id:)) ?? .section(.contacts)
    }

    func connection(of connector: Connector) -> SettingsEntry? {
        guard let info = catalog.info(forProvider: connector.provider) else { return nil }
        return info.listsAccounts ? .mailAccount(connector.id) : .service(info.id)
    }

    func addMailAccount() {
        guard let reading = readings.first(where: { $0.info.listsAccounts }) else { return }
        state.show(.section(.newMailAccount))
        flow.claim(SettingsSection.newMailAccount.rawValue)
        flow.open(reading.sockets)
    }

    func choose(_ group: SettingsGroup) {
        state.select(group, showing: entryIDs(of: group, readings).first)
    }

    func syncNow(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport.Result {
        await rules.syncNow(connector, capability).result
    }
}

struct SettingsBlock {
    let id: String
    var labelKey: String?
    var detailKey: String?
    let ids: [String]
}

enum SettingsKeys {
    static let valueEmpty = "settings.value.empty"
}

struct SettingsToast: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState

    var body: some View {
        if let key = state.toast {
            let act = state.toastUndo ?? state.toastRetry
            ToastView(message: state.toastName.map { Text(verbatim: appearance.format(key, $0)) } ?? appearance.text(key),
                      undoLabel: act == nil ? nil : appearance.text(state.toastUndo == nil ? "shell.action.retry" : "shell.action.undo"),
                      onUndo: act.map { run in { state.dismissToast(); run() } },
                      failed: state.toastFailed,
                      onDismiss: { state.dismissToast() })
                .id(state.toastSerial)
        }
    }
}
