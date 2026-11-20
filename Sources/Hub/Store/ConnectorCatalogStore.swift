import Design

public struct ConnectorCatalogStore: ConnectorCatalogPort {
    public let entries: [ConnectorInfo]

    init(entries: [ConnectorInfo]) {
        self.entries = entries
    }

    public func info(_ id: String) -> ConnectorInfo? { entries.first { $0.id == id } }

    public func info(forProvider provider: String) -> ConnectorInfo? {
        entries.first { $0.providers.contains(provider) }
    }

    public static let standard = ConnectorCatalogStore(entries: [
        ConnectorInfo(
            id: "google", access: .browser, companyOwned: false, fields: [],
            supplies: [.mail, .calendar, .contacts, .files],
            extras: [], listsAccounts: false, providers: ["google"], logo: ConnectorLogo(resource: "google", kind: .mark),
            hosts: ["accounts.google.com", "oauth2.googleapis.com", "gmail.googleapis.com", "people.googleapis.com", "www.googleapis.com"]),
        ConnectorInfo(
            id: "mailaccounts", access: .password, companyOwned: false, fields: [],
            supplies: [.mail], extras: [],
            listsAccounts: true, providers: ["imap", "microsoft"], logo: ConnectorLogo(resource: "mailaccounts", kind: .mark)),
        ConnectorInfo(
            id: "clickup", access: .key, companyOwned: false, fields: [ConnectorField(id: "token", secret: true)],
            supplies: [.tasks],
            extras: [], listsAccounts: false, providers: ["clickup"], logo: ConnectorLogo(resource: "clickup", kind: .mark),
            hosts: ["api.clickup.com"]),
        ConnectorInfo(
            id: "clockodo", access: .emailKey, companyOwned: false,
            fields: [ConnectorField(id: "email", secret: false), ConnectorField(id: "key", secret: true),
                     ConnectorField(id: "user", secret: false, optional: true)],
            supplies: [.time], extras: [], listsAccounts: false, providers: ["clockodo"],
            logo: ConnectorLogo(resource: "clockodo", kind: .full, ground: \.clockodoBlue), hosts: ["my.clockodo.com"]),
        ConnectorInfo(
            id: "claude", access: .key, companyOwned: false,
            fields: [ConnectorField(id: "key", secret: true),
                     ConnectorField(id: "model", secret: false, optional: true, fallbackKey: "settings.value.default", picked: true)],
            supplies: [.assistant], extras: [], listsAccounts: false, providers: ["claude"],
            logo: ConnectorLogo(resource: "claude", kind: .full, ground: \.claudeClay), hosts: ["api.anthropic.com"]),
        ConnectorInfo(
            id: "airtable", access: .key, companyOwned: true,
            fields: [ConnectorField(id: "base", secret: false), ConnectorField(id: "token", secret: true)],
            supplies: [.catalog, .stock, .customers],
            extras: [ConnectorExtra(id: "cache", capability: nil, kind: .clear, actionKey: "settings.action.clear")],
            listsAccounts: false,
            providers: ["airtable"], logo: ConnectorLogo(resource: "airtable", kind: .mark), hosts: ["api.airtable.com"]),
        ConnectorInfo(
            id: "sevdesk", access: .key, companyOwned: true, fields: [ConnectorField(id: "token", secret: true)],
            supplies: [.documents], extras: [], listsAccounts: false, providers: ["sevdesk"],
            logo: ConnectorLogo(resource: "sevdesk", kind: .full, ground: \.sevdeskRed), hosts: ["my.sevdesk.de"]),
        ConnectorInfo(
            id: "dhl", access: .key, companyOwned: true,
            fields: [ConnectorField(id: "key", secret: true), ConnectorField(id: "shipKey", secret: true, optional: true),
                     ConnectorField(id: "secret", secret: true, optional: true), ConnectorField(id: "user", secret: false, optional: true),
                     ConnectorField(id: "password", secret: true, optional: true),
                     ConnectorField(id: "billing", secret: false, optional: true)],
            supplies: [.shipping], extras: [], listsAccounts: false, providers: ["dhl"],
            logo: ConnectorLogo(resource: "dhl", kind: .wide, ground: \.dhlYellow), hosts: ["api-eu.dhl.com"]),
    ])
}
