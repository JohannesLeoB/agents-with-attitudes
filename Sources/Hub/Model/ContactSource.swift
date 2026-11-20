import Foundation

public struct ContactSource: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: ContactSourceKind
    public let account: String

    public init(id: String, kind: ContactSourceKind, account: String = "") {
        self.id = id
        self.kind = kind
        self.account = account
    }

    public static let airtable = ContactSource(id: ContactSourceKind.airtable.rawValue, kind: .airtable)

    public static let mail = ContactSource(id: ContactSourceKind.mail.rawValue, kind: .mail)

    static func googleID(_ connector: Connector.ID) -> String { ContactSourceKind.google.rawValue + "." + connector }

    public static func google(_ connector: Connector) -> ContactSource {
        ContactSource(id: googleID(connector.id), kind: .google, account: connector.account)
    }
}

public enum ContactSourceKind: String, CaseIterable, Sendable {
    case google
    case airtable
    case mail

    public var key: String { "settings.contacts.source." + rawValue }
}

public struct ContactFeed: Sendable {
    public let source: ContactSource
    public let port: any ContactFeedPort

    public init(source: ContactSource, port: any ContactFeedPort) {
        self.source = source
        self.port = port
    }
}

public struct ContactPerson: Equatable, Sendable, Codable {
    public let name: String
    public let address: String

    public init(name: String, address: String) {
        self.name = name
        self.address = address
    }
}
