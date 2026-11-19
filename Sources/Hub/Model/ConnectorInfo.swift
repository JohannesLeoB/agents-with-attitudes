import Core
import Design
import Foundation

public struct ConnectorInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let access: ConnectorAccess
    public let companyOwned: Bool
    public let fields: [ConnectorField]
    public let supplies: [Capability]
    public let extras: [ConnectorExtra]
    public let listsAccounts: Bool
    public let providers: [String]
    public let logo: ConnectorLogo?
    public let hosts: [String]

    init(id: String, access: ConnectorAccess, companyOwned: Bool, fields: [ConnectorField],
                supplies: [Capability], extras: [ConnectorExtra], listsAccounts: Bool, providers: [String],
                logo: ConnectorLogo?, hosts: [String] = []) {
        self.id = id
        self.access = access
        self.companyOwned = companyOwned
        self.fields = fields
        self.supplies = supplies
        self.extras = extras
        self.listsAccounts = listsAccounts
        self.providers = providers
        self.logo = logo
        self.hosts = hosts
    }

    public var nameKey: String { "settings.service." + id + ".name" }

    public func fieldKey(_ field: ConnectorField) -> String { "settings.service." + id + ".field." + field.id }

    public func extraKey(_ extra: ConnectorExtra) -> String { "settings.service." + id + ".extra." + extra.id }
}

public enum ConnectorAccess: String, Sendable {
    case browser
    case password
    case key
    case emailKey

    public var key: String { "settings.access." + rawValue }
}

public struct ConnectorExtra: Equatable, Sendable {
    public let id: String
    public let capability: Capability?
    public let kind: ConnectorExtraKind
    public let actionKey: String

    init(id: String, capability: Capability?, kind: ConnectorExtraKind, actionKey: String) {
        self.id = id
        self.capability = capability
        self.kind = kind
        self.actionKey = actionKey
    }
}

public struct ConnectorField: Equatable, Sendable {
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

public struct ConnectorValues: Equatable, Sendable {
    public var text: [String: String]

    public static let none = ConnectorValues(text: [:])
}

public enum ConnectorExtraKind: Sendable {
    case clear
}

public struct ConnectorReading: Identifiable, Equatable, Sendable {
    public var info: ConnectorInfo
    public var state: LinkState
    public var note: LinkNote?
    public var hint: Hint?
    public var connectors: [Connector]
    public var sockets: [Socket]
    public var supplies: [SupplyReading]
    public var heldSlots: Set<String> = []

    public var id: String { info.id }

    public var asksReconnect: Bool { state.isActive }

    public var lead: Connector? { connectors.first { LinkState($0.state) == state } ?? connectors.first }

    public var leadAddress: String? {
        guard let lead, lead.capabilities.contains(.mail), !lead.account.isEmpty else { return nil }
        return lead.account
    }

    public var step: ConnectorStep { step(wanting: Set(info.supplies)) }

    public func step(wanting wanted: Set<Capability>) -> ConnectorStep {
        let lead = lead
        switch state {
        case .connected, .working, .failed, .unreadable:
            return lead.map { .renew($0.id) } ?? .none
        case .notConnected:
            guard !info.listsAccounts else { return sockets.isEmpty ? .none : .add(sockets) }
            return SupplyEngine.socket(for: wanted, among: sockets).map { .add([$0]) } ?? .none
        case .connecting:
            return .none
        }
    }

    public var on: Set<Capability> { Set(supplies.filter(\.on).map(\.capability)) }
}

public enum SupplyEngine {
    public static func socket(for wanted: Set<Capability>, among sockets: [Socket]) -> Socket? {
        let fitting = sockets.filter { wanted.isSubset(of: $0.capabilities) }
        guard var socket = fitting.min(by: { $0.capabilities.count < $1.capabilities.count }) else { return nil }
        socket.capabilities = wanted
        return socket
    }

    public static func widened(_ renewal: Renewal, to capabilities: Set<Capability>, among sockets: [Socket]) -> Renewal? {
        let fitting = sockets.filter { $0.provider == renewal.socket.provider && capabilities.isSubset(of: $0.capabilities) }
        guard var socket = fitting.min(by: { $0.capabilities.count < $1.capabilities.count }) else { return nil }
        socket.capabilities = capabilities
        return Renewal(socket: socket, values: renewal.values)
    }
}

public enum ConnectorStep: Equatable, Sendable {
    case add([Socket])
    case renew(Connector.ID)
    case none
}

public struct SupplyReading: Identifiable, Equatable, Sendable {
    public var capability: Capability
    public var connector: Connector.ID?
    public var on: Bool
    public var syncs: Bool
    public var choice: CadenceChoice
    public var lastSync: Date?
    public var running: Bool

    public var id: String { (connector ?? "") + "|" + capability.rawValue }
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

public enum SettingsLabel: String, CaseIterable, Sendable {
    case version
    case branch
    case database

    public var key: String { "settings.label." + rawValue }
}

public enum SettingsTarget: Equatable, Codable, Sendable {
    case connector(String)

    private enum CodingKeys: String, CodingKey {
        case connector = "inlet"
    }
}
