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
            title = reading.map { appearance.string($0.info.nameKey) } ?? service
            meta = reading.map { appearance.string($0.state.key) } ?? ""
            line = reading.map { appearance.string($0.info.useKey) } ?? ""
            bad = reading?.state.isBad ?? false
            logo = reading?.info.logo
        case .section(let section):
            title = appearance.string(section.key)
            meta = Self.value(of: section, context: context, appearance: appearance)
            line = Self.line(of: section, context: context, appearance: appearance)
            bad = section == .projectFolder && context.folders.unreachable
            logo = nil
        case .area(let area):
            let shelf = context.areas.shelves[area]
            title = context.areas.title(area) ?? appearance.string(AreaCard.fallbackKey)
            meta = shelf.map { AreaCard.summary($0, packs: context.packs, appearance: appearance) } ?? ""
            line = shelf == nil ? appearance.string("stash.area.broken") : ""
            bad = shelf == nil
            logo = nil
            mark = context.areas.mark(area)
        case .dataset(let area, let dataset):
            let shelf = context.areas.shelves[area]
            let item = shelf?.datasets.first { $0.id == dataset }
            title = item?.name ?? dataset
            meta = shelf?.currentID == dataset ? appearance.string("settings.datasets.current") : ""
            line = item?.link?.title ?? ""
            bad = false
            logo = nil
            mark = item?.mark
        case nil:
            title = id
            meta = ""
            line = ""
            bad = false
            logo = nil
        }
        self.mark = mark ?? String(title.prefix(1))
    }

    @MainActor
    private static func value(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        switch section {
        case .appearance: appearance.string(context.state.appearance.key)
        case .packs: Format.number(context.packs.count)
        case .projectFolder: appearance.string(context.folders.statusKey)
        default: ""
        }
    }

    @MainActor
    private static func line(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        if section == .projectFolder { return appearance.string("projects.folder.use") }
        return context.state.detailKey(of: section).map { appearance.string($0) } ?? ""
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
