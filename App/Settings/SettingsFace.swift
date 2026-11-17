import AppKit
import Chrome
import Core
import Design
import Hub
import Project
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
        if let reading = readings.first(where: { $0.info.id == id }) {
            title = appearance.string(reading.info.nameKey)
            meta = appearance.string(reading.state.key)
            line = appearance.string(reading.info.useKey)
            bad = reading.state.isBad
            logo = reading.info.logo
        } else if let section = SettingsSection(rawValue: id) {
            title = appearance.string(section.key)
            meta = Self.value(of: section, context: context, appearance: appearance)
            line = Self.line(of: section, context: context, appearance: appearance)
            bad = section == .projectFolder && context.folders.unreachable
            logo = nil
        } else {
            title = id
            meta = ""
            line = ""
            bad = false
            logo = nil
        }
        mark = String(title.prefix(1))
    }

    @MainActor
    private static func value(of section: SettingsSection, context: SettingsContext, appearance: Appearance) -> String {
        switch section {
        case .appearance: appearance.string(context.state.appearance.key)
        case .datasets: Format.number(context.areas.ids.reduce(0) { $0 + (context.areas.shelves[$1]?.datasets.count ?? 0) })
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
