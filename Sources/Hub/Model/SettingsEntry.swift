import Core
import Design
import Foundation

public enum SettingsEntry: Hashable, Sendable {
    case section(SettingsSection)
    case service(String)
    case area(String)
    case dataset(area: String, dataset: String)
    case pack(String)
    case mailbox(String)
    case mailAccount(String)
    case form(String)

    public init?(id: String) {
        if let section = SettingsSection(rawValue: id) {
            self = .section(section)
            return
        }
        guard let dot = id.firstIndex(of: ".") else { return nil }
        let rest = String(id[id.index(after: dot)...])
        switch id[..<dot] {
        case "service": self = .service(rest)
        case "area": self = .area(rest)
        case "pack": self = .pack(rest)
        case "mailbox": self = .mailbox(rest)
        case "mailAccount": self = .mailAccount(rest)
        case "form": self = .form(rest)
        case "dataset":
            guard let split = rest.firstIndex(of: ".") else { return nil }
            self = .dataset(area: String(rest[..<split]), dataset: String(rest[rest.index(after: split)...]))
        default: return nil
        }
    }

    public var id: String {
        switch self {
        case .section(let section): section.rawValue
        case .service(let service): "service." + service
        case .area(let area): "area." + area
        case .dataset(let area, let dataset): "dataset." + area + "." + dataset
        case .pack(let pack): "pack." + pack
        case .mailbox(let connector): "mailbox." + connector
        case .mailAccount(let connector): "mailAccount." + connector
        case .form(let section): "form." + section
        }
    }

    public var group: SettingsGroup {
        switch self {
        case .section(let section): section.group
        case .service, .mailAccount: .connections
        case .area: .areas
        case .dataset(let area, _): .stashArea(area)
        case .pack: .company
        case .mailbox: .mail
        case .form: .projects
        }
    }
}
