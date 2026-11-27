import Chrome
import Core
import Design
import Hub
import Project
import Shell
import Stash
import SwiftUI

struct SettingsFace: Identifiable {
    let id: String
    let title: String
    let mark: MarkFace
    let meta: String
    let line: String
    let bad: Bool

    @MainActor
    init(id: String, context: SettingsContext, readings: [ConnectorReading], appearance: Appearance) {
        self.id = id
        var letter: String?
        var logo: ConnectorLogo?
        switch SettingsEntry(id: id) {
        case .service(let service):
            let reading = readings.first { $0.info.id == service }
            let failure = Self.failure(acted: service, hint: reading?.state.isBad == true ? reading?.hint : nil, context: context, appearance: appearance)
            title = reading.map { appearance.string($0.info.nameKey) } ?? service
            meta = reading.map { Self.state($0, appearance: appearance) } ?? ""
            line = failure ?? reading.map { ConnectorWords.supplies(Self.supplies($0), appearance: appearance) } ?? ""
            logo = reading?.info.logo
        case .mailAccount(let id):
            let connector = context.mailAccounts(readings).first { $0.id == id }
            let state = connector.map { LinkState($0.state) }
            let hint: Hint? = if case .failed(let hint) = connector?.state { hint } else { nil }
            let failure = Self.failure(acted: SettingsEntry.mailAccount(id).id, hint: hint, context: context, appearance: appearance)
            title = connector.map { $0.account.isEmpty ? appearance.string($0.title) : $0.account } ?? id
            meta = state.map { appearance.string($0.key) } ?? ""
            let supplies = readings.first { $0.info.listsAccounts }?.info.supplies ?? []
            line = failure ?? connector.map { connector in
                ConnectorWords.supplies(supplies.filter(connector.capabilities.contains), appearance: appearance)
            } ?? ""
        case .section(let section):
            title = appearance.string(section.key)
            meta = Self.value(of: section, context: context, appearance: appearance)
            line = Self.line(of: section, context: context, appearance: appearance)
        case .area(let area):
            let shelf = context.areas.shelves[area]
            title = context.areas.title(area) ?? appearance.string(AreaCard.fallbackKey)
            meta = shelf.map { AreaCard.summary($0, packs: context.packs, appearance: appearance) } ?? ""
            line = shelf == nil ? appearance.string("stash.area.broken") : ""
            letter = context.areas.mark(area)
        case .dataset(let area, let dataset):
            let shelf = context.areas.shelves[area]
            let item = shelf?.datasets.first { $0.id == dataset }
            title = item?.name ?? dataset
            meta = shelf?.currentID == dataset ? appearance.string("settings.datasets.current") : ""
            line = shelf?.hint(dataset, appearance) ?? item?.link?.title(appearance) ?? ""
            letter = item?.mark
        case .pack(let id):
            let pack = context.packs.first { $0.id == id }
            title = pack?.title ?? id
            meta = pack.map { PackCard.summary($0, appearance: appearance) } ?? ""
            line = pack.map { PackCard.switchedOn($0, context: context, appearance: appearance) } ?? ""
        case .form(let id):
            let section = context.form.form.sections.first { $0.id == id }
            title = section.map { ProjectFormCard.title($0, appearance: appearance) } ?? id
            meta = section.map { ProjectFormCard.on($0.fields.filter(\.on).count, of: $0.fields.count, appearance: appearance) } ?? ""
            line = section.map { ProjectFormCard.names($0.fields, appearance: appearance) } ?? ""
        case .mailbox(let id):
            let connector = context.mailbox(id, readings)
            let state = connector.map { LinkState($0.state) }
            title = connector.map { MailboxCard.name($0, state: context.state, appearance: appearance) } ?? id
            meta = state.map { appearance.string($0.key) } ?? ""
            line = connector.map { $0.account.isEmpty ? appearance.string($0.title) : $0.account } ?? ""
        case nil:
            title = id
            meta = ""
            line = ""
        }
        bad = context.alerts(id, readings)
        self.mark = logo.map { .logo($0) } ?? .text(letter ?? String(Initials.from(title).prefix(1)))
    }

    var titleTruncation: Text.TruncationMode { title.contains("@") ? .middle : .tail }

    private static func state(_ reading: ConnectorReading, appearance: Appearance) -> String {
        ConnectorWords.label(reading.state, share: ConnectorWords.share(reading.note), appearance: appearance)
    }

    static func supplies(_ reading: ConnectorReading) -> [Capability] {
        guard reading.lead != nil else { return reading.info.supplies.filter(reading.on.contains) }
        return reading.info.supplies.filter { capability in reading.connectors.contains { $0.capabilities.contains(capability) } }
    }

    @MainActor
    private static func failure(acted id: String, hint: Hint?, context: SettingsContext, appearance: Appearance) -> String? {
        let flow = context.flow
        let shown = flow.actedOn == id && !flow.busy ? flow.failure ?? hint : hint
        return shown.map { appearance.format("settings.failed.title", $0.line(appearance)) }
    }

    @MainActor
    private static func value(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        let state = context.state
        switch section {
        case .profile: return state.profile.name
        case .appearance: return appearance.string(state.appearance.key)
        case .lock: return appearance.string(state.lockOn ? state.lockDelay.key : "settings.lock.off")
        case .account: return AccountCard.connected(context, appearance: appearance)
        case .companyData: return state.company[CompanyEntry.name.rawValue] ?? ""
        case .drawsTemplates: return (state.drawsTemplates as NSString).lastPathComponent
        case .templates: return state.currentTemplate?.name ?? ""
        case .projectFolder: return appearance.string(context.folders.statusKey)
        case .places: return appearance.string(context.earth.state.key)
        case .folderScheme: return FolderSchemeCard.count(context.folders.paths.count, appearance: appearance)
        case .folderRoles:
            let dangling = context.folders.dangling.count
            return dangling > 0 ? FolderRolesCard.dangling(dangling, appearance: appearance) : ""
        case .formStarts:
            return ProjectFormCard.on(context.form.form.starts.count, of: ProjectStart.allCases.count, appearance: appearance)
        case .formPhases: return Format.number(context.form.form.phases.count)
        case .formKinds: return Format.number(context.form.form.kinds.count)
        case .formComplete: return Format.number(context.form.form.complete.count)
        case .dataFlows: return DataFlowCard.summary(context.flows, appearance: appearance)
        default: return ""
        }
    }

    @MainActor
    private static func line(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        let form = context.form.form
        switch section {
        case .projectFolder:
            return Format.join([context.folders.root?.lastPathComponent, context.roots.current().map { driveRootName($0, appearance) }]
                .compactMap { $0 })
        case .places: return context.earth.folder.lastPathComponent
        case .formStarts: return form.starts.map { appearance.string($0.key) }.joined(separator: ", ")
        case .formPhases: return form.phases.joined(separator: ", ")
        case .formKinds: return form.kinds.joined(separator: ", ")
        case .formComplete: return ProjectFormCard.required(form, appearance: appearance).filter { form.complete.contains($0.id) }.map(\.label).joined(separator: ", ")
        default: return context.state.detailKey(of: section).map { appearance.string($0) } ?? ""
        }
    }
}

extension LinkState {
    var connection: ConnectionState {
        switch self {
        case .connected: .connected
        case .connecting: .connecting
        case .working: .working
        case .notConnected: .notConnected
        case .failed: .failed
        case .unreadable: .unreadable
        }
    }
}

extension FolderConnectorState {
    var linkState: LinkState {
        if unreachable { return .failed }
        return connected ? .connected : .notConnected
    }

    var statusKey: String { linkState.key }
}
