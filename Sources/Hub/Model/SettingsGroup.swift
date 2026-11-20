import Core
import Design
import Foundation

public enum SettingsGroup: Hashable, Sendable {
    case me
    case company
    case connections
    case mail
    case projects
    case areas
    case stashArea(String)
    case system

    public static let listed: [SettingsGroup] = [.me, .company, .connections, .mail, .projects, .areas, .system]

    public var id: String {
        switch self {
        case .me: "me"
        case .company: "company"
        case .connections: "connections"
        case .mail: "mail"
        case .projects: "projects"
        case .areas: "areas"
        case .stashArea(let area): "stashArea." + area
        case .system: "system"
        }
    }

    public var listedAs: SettingsGroup {
        if case .stashArea = self { return .areas }
        return self
    }

    public var key: String { "settings.group." + listedAs.id }

    public var symbol: String {
        switch self {
        case .me: "person"
        case .company: "building"
        case .connections: "plug"
        case .mail: "envelope"
        case .projects: "folder"
        case .areas, .stashArea: "grid"
        case .system: "system"
        }
    }

    public var sections: [SettingsSection] { SettingsSection.allCases.filter { $0.group == self } }
}
