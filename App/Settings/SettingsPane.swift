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
    static func make(assembly: Assembly, desk: DeskState, areas: AreaBoard, lock: LockState) -> SettingsPane {
        let inbox = assembly.inbox
        let flow = AccountFlow(setup: assembly.connections.setup, added: { await inbox.selectAccount($0) })
        return SettingsPane(context: SettingsContext(
            state: assembly.settings, catalog: assembly.catalog, setup: assembly.connections.setup, rules: assembly.connections.rules,
            keychain: assembly.keychain, flow: flow, privacy: AssistantPrivacy(store: assembly.privacyStore), inbox: inbox, desk: desk,
            conversation: assembly.conversation, center: CenterChoice(), access: assembly.connections.access,
            roots: assembly.roots, areas: areas, folders: assembly.folders, form: assembly.form, lock: lock,
            account: AccountActions(), clearCache: { assembly.reshelve() }))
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
                ForEach(SettingsGroup.listed, id: \.self) { group in
                    let selected = context.state.group.listedAs == group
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
        let failed = Set(readings.filter { $0.state == .failed }.map { SettingsEntry.service($0.info.id).id })
        LaneRail(marks: items(readings: readings, failed: failed))
    }

    private func face(_ id: String, _ readings: [IntegrationReading]) -> SettingsFace {
        SettingsFace(id: id, context: context, readings: readings, appearance: appearance)
    }

    private func items(readings: [IntegrationReading], failed: Set<String>) -> [RailMark] {
        switch lane {
        case .leading:
            return SettingsGroup.listed.map { group in
                RailMark(id: "group." + group.id, face: .icon(Icon(rawValue: group.symbol) ?? .system),
                              help: appearance.text(group.key), selected: state.group.listedAs == group, dot: false) { context.choose(group) }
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
    let lock: LockState
    let account: AccountActions
    let clearCache: () -> Void

    var readings: [IntegrationReading] { IntegrationReadEngine.readAll(catalog, setup: setup, rules: rules) }

    var entry: SettingsEntry? { state.front.flatMap(SettingsEntry.init(id:)) }

    var landing: SettingsEntry? {
        switch entry {
        case .area(let area):
            return areas.ids.contains(area) ? nil : areas.ids.first.map(SettingsEntry.area)
        case .dataset(let area, let dataset):
            guard let shelf = areas.shelves[area] else { return areas.ids.first.map(SettingsEntry.area) }
            return shelf.datasets.contains { $0.id == dataset } ? nil : shelf.datasets.first.map { .dataset(area: area, dataset: $0.id) }
        case .mailbox(let inlet):
            return mailbox(inlet, readings) == nil ? .section(.allMailboxes) : nil
        case .pack(let pack):
            return packs.contains { $0.id == pack } ? nil : .section(.companyData)
        case .form(let section):
            return form.form.sections.contains { $0.id == section } ? nil : .section(.formStarts)
        default:
            return nil
        }
    }

    var packs: [PackInfo] {
        areas.ids.lazy.compactMap { areas.shelves[$0]?.installedPacks }.first ?? []
    }

    var groupTitle: PaneTitle {
        guard case .stashArea(let area) = state.group else { return .key(state.group.key) }
        return areas.title(area).map(PaneTitle.verbatim) ?? .key(AreaCard.fallbackKey)
    }

    func entryIDs(_ readings: [IntegrationReading]) -> [String] {
        entryIDs(of: state.group, readings)
    }

    func entryIDs(of group: SettingsGroup, _ readings: [IntegrationReading]) -> [String] {
        blocks(of: group, readings).flatMap(\.ids)
    }

    func blocks(of group: SettingsGroup, _ readings: [IntegrationReading]) -> [SettingsBlock] {
        let sections = group.sections.filter { $0 != .lock || lock.available }.map(\.rawValue)
        switch group {
        case .connections:
            return [SettingsBlock(id: "integrations", ids: readings.map { SettingsEntry.service($0.info.id).id } + [SettingsSection.contacts.rawValue]),
                    SettingsBlock(id: "keys", labelKey: "settings.tiles.keys", ids: [SettingsSection.keyInventory.rawValue])]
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
                                  ids: [SettingsSection.formStarts, .formPhases, .formKinds].map(\.rawValue)
                                      + form.form.sections.map { SettingsEntry.form($0.id).id })]
        case .areas:
            return [SettingsBlock(id: "areas", ids: areas.ids.map { SettingsEntry.area($0).id })]
        case .stashArea(let area):
            return [SettingsBlock(id: group.id, ids: (areas.shelves[area]?.datasets ?? []).map { SettingsEntry.dataset(area: area, dataset: $0.id).id })]
        default:
            return [SettingsBlock(id: group.id, ids: sections)]
        }
    }

    func mailboxes(_ readings: [IntegrationReading]) -> [Inlet] {
        var seen = Set<Inlet.ID>()
        return readings.flatMap(\.inlets).filter { $0.capabilities.contains(.mail) && seen.insert($0.id).inserted }
    }

    func mailbox(_ id: Inlet.ID, _ readings: [IntegrationReading]) -> Inlet? {
        mailboxes(readings).first { $0.id == id }
    }

    var mailAccounts: IntegrationReading? {
        readings.first { $0.info.listsAccounts }
    }

    func choose(_ group: SettingsGroup) {
        state.select(group, showing: entryIDs(of: group, readings).first)
    }

    func syncNow(_ inlet: Inlet.ID, _ capability: Capability) async -> SyncReport.Result {
        await rules.syncNow(inlet, capability).result
    }
}

struct SettingsBlock {
    let id: String
    var labelKey: String?
    var detailKey: String?
    let ids: [String]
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
