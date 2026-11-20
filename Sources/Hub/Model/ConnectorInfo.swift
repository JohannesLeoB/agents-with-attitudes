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
