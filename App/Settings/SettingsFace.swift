import AppKit
import Chrome
import Core
import Design
import Hub
import Project
import Stash
import SwiftUI

struct SettingsFace: Identifiable {
    let id: String
    let title: String
    let mark: String
    let meta: String
    let line: String
    let bad: Bool
    let logo: IntegrationLogo?

    @MainActor
    init(id: String, context: SettingsContext, readings: [IntegrationReading], appearance: Appearance) {
        self.id = id
        var mark: String?
        switch SettingsEntry(id: id) {
        case .service(let service):
            let reading = readings.first { $0.info.id == service }
            let failure = Self.failure(acted: service, hint: reading?.state.isBad == true ? reading?.hint : nil, context: context, appearance: appearance)
            title = reading.map { appearance.string($0.info.nameKey) } ?? service
            meta = reading.map { Self.state($0, appearance: appearance) } ?? ""
            line = failure ?? reading.map { appearance.string($0.info.useKey) } ?? ""
            logo = reading?.info.logo
        case .mailAccount(let id):
            let inlet = context.mailAccounts(readings).first { $0.id == id }
            let state = inlet.map { LinkState($0.state) }
            let hint: Hint? = if case .failed(let hint) = inlet?.state { hint } else { nil }
            let failure = Self.failure(acted: SettingsEntry.mailAccount(id).id, hint: hint, context: context, appearance: appearance)
            title = inlet.map { $0.account.isEmpty ? appearance.string($0.title) : $0.account } ?? id
            meta = state.map { appearance.string($0.key) } ?? ""
            line = failure ?? inlet.map { appearance.string($0.title) } ?? ""
            logo = nil
        case .section(let section):
            title = appearance.string(section.key)
            meta = Self.value(of: section, context: context, appearance: appearance)
            line = Self.line(of: section, context: context, appearance: appearance)
            logo = nil
        case .area(let area):
            let shelf = context.areas.shelves[area]
            title = context.areas.title(area) ?? appearance.string(AreaCard.fallbackKey)
            meta = shelf.map { AreaCard.summary($0, packs: context.packs, appearance: appearance) } ?? ""
            line = shelf == nil ? appearance.string("stash.area.broken") : ""
            logo = nil
            mark = context.areas.mark(area)
        case .dataset(let area, let dataset):
            let shelf = context.areas.shelves[area]
            let item = shelf?.datasets.first { $0.id == dataset }
            title = item?.name ?? dataset
            meta = shelf?.currentID == dataset ? appearance.string("settings.datasets.current") : ""
            line = shelf?.hint(dataset) ?? item?.link?.title ?? ""
            logo = nil
            mark = item?.mark
        case .pack(let id):
            let pack = context.packs.first { $0.id == id }
            title = pack?.title ?? id
            meta = pack.map { PackCard.summary($0, appearance: appearance) } ?? ""
            line = pack.map { PackCard.switchedOn($0, context: context, appearance: appearance) } ?? ""
            logo = nil
        case .form(let id):
            let section = context.form.form.sections.first { $0.id == id }
            title = section.map { ProjectFormCard.title($0, appearance: appearance) } ?? id
            meta = section.map { ProjectFormCard.on($0.fields.filter(\.on).count, of: $0.fields.count, appearance: appearance) } ?? ""
            line = section.map { ProjectFormCard.names($0.fields, appearance: appearance) } ?? ""
            logo = nil
        case .mailbox(let id):
            let inlet = context.mailbox(id, readings)
            let state = inlet.map { LinkState($0.state) }
            title = inlet.map { MailboxCard.name($0, state: context.state, appearance: appearance) } ?? id
            meta = state.map { appearance.string($0.key) } ?? ""
            line = inlet.map { $0.account.isEmpty ? appearance.string($0.title) : $0.account } ?? ""
            logo = nil
        case nil:
            title = id
            meta = ""
            line = ""
            logo = nil
        }
        bad = context.alerts(id, readings)
        self.mark = mark ?? String(Initials.from(title).prefix(1))
    }

    var titleTruncation: Text.TruncationMode { title.contains("@") ? .middle : .tail }

    private static func state(_ reading: IntegrationReading, appearance: Appearance) -> String {
        let state = appearance.string(reading.state.key)
        guard case .working(_, let done, let total) = reading.note, total > 0 else { return state }
        let share = (Double(done) / Double(total)).formatted(.percent.precision(.fractionLength(0)).locale(appearance.locale))
        return state + " \u{00B7} " + share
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
        case .templates: return state.currentTemplate?.name ?? ""
        case .projectFolder: return appearance.string(context.folders.statusKey)
        case .folderScheme: return FolderSchemeCard.count(context.folders.paths.count, appearance: appearance)
        case .folderRoles:
            let dangling = context.folders.dangling.count
            return dangling > 0 ? FolderRolesCard.dangling(dangling, appearance: appearance) : ""
        case .formStarts:
            return ProjectFormCard.on(context.form.form.starts.count, of: ProjectStart.allCases.count, appearance: appearance)
        case .formPhases: return Format.number(context.form.form.phases.count)
        case .formKinds: return Format.number(context.form.form.kinds.count)
        case .places: return context.earth.folder.lastPathComponent
        case .dataFlows: return DataFlowCard.summary(context.flows, appearance: appearance)
        default: return ""
        }
    }

    @MainActor
    private static func line(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        let form = context.form.form
        switch section {
        case .projectFolder:
            return [context.folders.root?.lastPathComponent, context.roots.current().map { driveRootName($0, appearance) }]
                .compactMap { $0 }.joined(separator: " \u{00B7} ")
        case .formStarts: return form.starts.map { appearance.string($0.key) }.joined(separator: ", ")
        case .formPhases: return form.phases.joined(separator: ", ")
        case .formKinds: return form.kinds.joined(separator: ", ")
        default: return context.state.detailKey(of: section).map { appearance.string($0) } ?? ""
        }
    }
}

struct SettingsFaceMark: View {
    @Environment(\.appearance) private var appearance
    let face: SettingsFace

    var body: some View {
        if let logo = face.logo, let image = logo.image {
            let side = logo.side(field: Tokens.Size.symbolSize, mark: Tokens.Spacing.step16)
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .frame(width: Raster.mark, height: Raster.mark)
                .background(appearance.color(logo.ground))
        } else {
            Text(verbatim: face.mark)
        }
    }
}

extension IntegrationLogo {
    var image: NSImage? { NSImage(named: resource) }

    var ground: KeyPath<Colors, ColorValue> {
        switch resource {
        case "claude": \.claudeClay
        case "sevdesk": \.sevdeskRed
        case "clockodo": \.clockodoBlue
        case "dhl": \.dhlYellow
        default: \.sheet
        }
    }

    func side(field: Double, mark: Double) -> CGFloat {
        switch kind {
        case .full: CGFloat(field)
        case .wide: CGFloat(field - Tokens.Spacing.step8)
        case .mark: CGFloat(mark)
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
    var status: ConnectionState {
        if unreachable { return .failed }
        return connected ? .connected : .notConnected
    }

    var statusKey: String {
        if unreachable { return "projects.folder.state.unreachable" }
        return connected ? "projects.folder.state.connected" : "projects.folder.state.none"
    }
}
