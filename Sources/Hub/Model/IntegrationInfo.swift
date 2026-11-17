import Core
import Foundation

public struct IntegrationInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let access: IntegrationAccess
    public let companyOwned: Bool
    public let fields: [IntegrationField]
    let areas: [IntegrationArea]
    public let extras: [IntegrationExtra]
    public let listsAccounts: Bool
    public let providers: [String]
    public let logo: IntegrationLogo?
    public let hosts: [String]

    init(id: String, access: IntegrationAccess, companyOwned: Bool, fields: [IntegrationField],
                areas: [IntegrationArea], extras: [IntegrationExtra], listsAccounts: Bool, providers: [String],
                logo: IntegrationLogo?, hosts: [String] = []) {
        self.id = id
        self.access = access
        self.companyOwned = companyOwned
        self.fields = fields
        self.areas = areas
        self.extras = extras
        self.listsAccounts = listsAccounts
        self.providers = providers
        self.logo = logo
        self.hosts = hosts
    }

    public var nameKey: String { "settings.service." + id + ".name" }

    public var useKey: String { "settings.service." + id + ".use" }

    public func fieldKey(_ field: IntegrationField) -> String { "settings.service." + id + ".field." + field.id }

    public func areaKey(_ area: IntegrationArea) -> String { "settings.service." + id + ".area." + area.id }

    public func extraKey(_ extra: IntegrationExtra) -> String { "settings.service." + id + ".extra." + extra.id }
}

public enum IntegrationAccess: String, Sendable {
    case browser
    case password
    case key
    case emailKey

    public var key: String { "settings.access." + rawValue }
}

public struct IntegrationArea: Equatable, Sendable {
    let id: String
    let capability: Capability?

    init(id: String, capability: Capability?) {
        self.id = id
        self.capability = capability
    }
}

public struct IntegrationExtra: Equatable, Sendable {
    public let id: String
    public let capability: Capability?
    public let kind: IntegrationExtraKind
    public let actionKey: String

    init(id: String, capability: Capability?, kind: IntegrationExtraKind, actionKey: String) {
        self.id = id
        self.capability = capability
        self.kind = kind
        self.actionKey = actionKey
    }
}

public struct IntegrationField: Equatable, Sendable {
    public let id: String
    public let secret: Bool
    let optional: Bool
    public let fallbackKey: String?
    public let picked: Bool

    init(id: String, secret: Bool, optional: Bool = false, fallbackKey: String? = nil, picked: Bool = false) {
        self.id = id
        self.secret = secret
        self.optional = optional
        self.fallbackKey = fallbackKey
        self.picked = picked
    }
}

public struct IntegrationLogo: Equatable, Sendable {
    public enum Kind: Sendable {
        case full
        case wide
        case mark
    }

    public let resource: String
    public let kind: Kind

    init(resource: String, kind: Kind) {
        self.resource = resource
        self.kind = kind
    }
}

public struct IntegrationValues: Equatable, Sendable {
    public var text: [String: String]

    public static let none = IntegrationValues(text: [:])
}

public enum IntegrationExtraKind: Sendable {
    case clear
}

public struct IntegrationReading: Identifiable, Equatable, Sendable {
    public var info: IntegrationInfo
    public var state: LinkState
    public var note: LinkNote?
    public var hint: Hint?
    public var inlets: [Inlet]
    public var offers: [Offer]
    public var areas: [AreaReading]
    public var heldSlots: Set<String> = []

    public var id: String { info.id }

    public var asksReconnect: Bool { state.isActive }

    public var lead: Inlet? { inlets.first { LinkState($0.state) == state } ?? inlets.first }

    public var leadAddress: String? {
        guard let lead, lead.capabilities.contains(.mail), !lead.account.isEmpty else { return nil }
        return lead.account
    }

    public var step: IntegrationStep {
        let lead = lead
        switch state {
        case .connected, .working, .failed, .unreadable:
            return lead.map { .renew($0.id) } ?? .none
        case .notConnected:
            return offers.isEmpty ? .none : .add(offers)
        case .connecting:
            return .none
        }
    }
}

public enum IntegrationStep: Equatable, Sendable {
    case add([Offer])
    case renew(Inlet.ID)
    case none
}

public struct AreaReading: Identifiable, Equatable, Sendable {
    public var area: IntegrationArea
    public var inlet: Inlet.ID
    public var account: String
    public var capability: Capability
    public var choice: CadenceChoice
    public var lastSync: Date?
    public var running: Bool

    public var id: String { inlet + "|" + area.id }
}

public enum SettingsSection: String, CaseIterable, Sendable, Identifiable {
    case profile
    case appearance
    case lock
    case account
    case companyData
    case contacts
    case newMailAccount
    case allMailboxes
    case templates
    case projectFolder
    case folderScheme
    case folderRoles
    case formStarts
    case formPhases
    case formKinds
    case places
    case dataFlows
    case assistant
    case about

    public var id: String { rawValue }

    public var group: SettingsGroup {
        switch self {
        case .profile, .appearance, .lock, .account: .me
        case .companyData: .company
        case .contacts, .newMailAccount: .connections
        case .allMailboxes, .templates: .mail
        case .projectFolder, .folderScheme, .folderRoles, .formStarts, .formPhases, .formKinds: .projects
        case .places, .dataFlows, .assistant, .about: .system
        }
    }

    public var key: String { "settings.section." + rawValue }

    public var detailKey: String? {
        switch self {
        case .contacts, .newMailAccount, .projectFolder, .formStarts, .formPhases, .formKinds: nil
        default: "settings.section." + rawValue + ".detail"
        }
    }
}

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
        case .mailbox(let inlet): "mailbox." + inlet
        case .mailAccount(let inlet): "mailAccount." + inlet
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

public enum SettingsLabel: String, CaseIterable, Sendable {
    case version
    case branch
    case database

    public var key: String { "settings.label." + rawValue }
}

public enum SettingsTarget: Equatable, Codable, Sendable {
    case inlet(String)
}
