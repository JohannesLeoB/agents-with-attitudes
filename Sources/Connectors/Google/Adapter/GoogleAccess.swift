import Assistant
import Core
import Foundation
import Hub
import Mail

public struct GoogleAccess: ConnectorProviderPort {
    public static let providerID = "google"
    static let loopbackHost = "127.0.0.1"

    public let id: ID = GoogleAccess.providerID
    public let capabilities: Set<Capability> = [.mail, .calendar, .contacts, .files]
    public let form: [Field] = []
    public let presets: [Preset] = []
    public let signIn: any SignInPort
    public let probe: any ProbePort
    private let oauth: OAuthClient
    private let flight: RefreshFlight<StoredToken>
    private let drive: DriveConfig
    private let roots: DriveRootStore?
    private let clock: @Sendable () -> Date
    private let policy: RequestPolicy
    private let cache = MessageCacheStore()

    public init(config: ClientConfig, drive: DriveConfig, http: any HttpPort = URLSession.shared,
                openBrowser: @escaping @Sendable (URL) async -> Bool, acceptedPage: String, unreadablePage: String,
                roots: DriveRootStore? = nil, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.init(config: config, drive: drive, http: http, openBrowser: openBrowser,
                  makeRedirect: { LoopbackServer(host: Self.loopbackHost, acceptedPage: acceptedPage, unreadablePage: unreadablePage) },
                  roots: roots, clock: clock, policy: .standard)
    }

    init(config: ClientConfig, drive: DriveConfig, http: any HttpPort, openBrowser: @escaping @Sendable (URL) async -> Bool,
         makeRedirect: @escaping @Sendable () -> any RedirectPort, roots: DriveRootStore?,
         clock: @escaping @Sendable () -> Date, policy: RequestPolicy) {
        let oauth = OAuthClient(config: config, http: http)
        self.oauth = oauth
        self.drive = drive
        self.roots = roots
        self.clock = clock
        self.policy = policy
        signIn = SignInClient(oauth: oauth, openBrowser: openBrowser, makeRedirect: makeRedirect, clock: clock)
        let flight = RefreshFlight<StoredToken>()
        self.flight = flight
        probe = ProbeClient(oauth: oauth, clock: clock, policy: policy, flight: flight)
    }

    public func adapter<P>(_ port: P.Type, for connector: Connector, _ grant: Grant, renewal: GrantRenewal) throws -> P {
        let key = ObjectIdentifier(port)
        guard let capability = Self.capability(of: key) else {
            throw HubFailure.provider(Hint(text: HintEngine.unknownPortText, detail: String(describing: port)))
        }
        guard connector.capabilities.contains(capability) else { throw HubFailure.capabilityMissing(connector.id, capability) }
        let tokens = oauth.tokens(try StoredToken(grant: grant), clock: clock, flight: flight, renewal: renewal)
        guard let typed = make(key, connector: connector, tokens: tokens) as? P else {
            throw HubFailure.capabilityMissing(connector.id, capability)
        }
        return typed
    }

    public func sockets(personal: Owner) -> [Socket] {
        [
            Socket(id: "socket.gmail", provider: id, title: "offer.gmail", capabilities: [.mail], owner: personal, way: .signIn),
            Socket(id: "socket.google", provider: id, title: "offer.google", capabilities: capabilities, owner: personal,
                  way: .signIn),
        ]
    }

    public func classify(_ error: any Error) -> Classification { GoogleFailureEngine.classify(error) }

    private func make(_ key: ObjectIdentifier, connector: Connector, tokens: TokenClient<StoredToken>) -> Any? {
        func requests(_ product: Product) -> RequestClient {
            RequestClient(http: oauth.http, tokens: tokens, product: product)
        }
        func driveClient() -> DriveClient {
            DriveClient(requests: requests(.drive), forbiddenFolderIDs: drive.forbiddenFolderIDs)
        }
        switch key {
        case ObjectIdentifier((any MailTransportPort).self), ObjectIdentifier((any GmailPort).self):
            return GmailMailClient(gmail: GmailClient(requests: requests(.gmail), policy: policy))
        case ObjectIdentifier((any MailSearchPort).self):
            return MailSearchClient(gmail: GmailClient(requests: requests(.gmail), policy: policy), cache: cache,
                                    account: connector.id)
        case ObjectIdentifier((any FilesPort).self):
            return DriveFilesClient(drive: driveClient(), projectsRoot: roots?.current()?.id ?? drive.projectsRoot)
        case ObjectIdentifier((any Assistant.DrivePort).self):
            return DriveListingClient(drive: driveClient(), offers: drive.offers)
        case ObjectIdentifier((any CalendarPort).self):
            return CalendarListingClient(calendar: CalendarClient(requests: requests(.calendar), clock: clock))
        case ObjectIdentifier((any GoogleContactsPort).self):
            return ContactSearchClient(contacts: ContactsClient(requests: requests(.contacts)))
        case ObjectIdentifier((any ContactSavePort).self):
            return ContactSaveClient(contacts: ContactsClient(requests: requests(.contacts)))
        case ObjectIdentifier((any EventSavePort).self):
            return EventSaveClient(calendar: CalendarClient(requests: requests(.calendar), clock: clock))
        default:
            return nil
        }
    }

    private static func capability(of key: ObjectIdentifier) -> Capability? {
        switch key {
        case ObjectIdentifier((any MailTransportPort).self), ObjectIdentifier((any GmailPort).self),
             ObjectIdentifier((any MailSearchPort).self): .mail
        case ObjectIdentifier((any FilesPort).self), ObjectIdentifier((any Assistant.DrivePort).self): .files
        case ObjectIdentifier((any CalendarPort).self), ObjectIdentifier((any EventSavePort).self): .calendar
        case ObjectIdentifier((any GoogleContactsPort).self), ObjectIdentifier((any ContactSavePort).self): .contacts
        default: nil
        }
    }
}
