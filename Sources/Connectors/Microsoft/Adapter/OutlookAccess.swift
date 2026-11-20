import Assistant
import Core
import Foundation
import Hub
import Mail

public struct OutlookAccess: ConnectorProviderPort {
    public static let providerID = "microsoft"
    public static let clientFileName = "microsoft-client.json"
    static let loopbackHost = "localhost"
    static let endpoints = OAuthMailEndpoints(
        incomingHost: "outlook.office365.com", incomingPort: 993, outgoingHost: "smtp.office365.com", outgoingPort: 587,
        serverFilesSent: true)

    public let id: ID = OutlookAccess.providerID
    public let capabilities: Set<Capability> = [.mail]
    public let form: [Field] = []
    public let presets: [Preset] = []
    public let signIn: any SignInPort
    public let probe: any ProbePort
    private let oauth: OAuthClient
    private let mail = OAuthMailClient()
    private let flight: RefreshFlight<StoredToken>
    private let clock: @Sendable () -> Date

    public init(config: ClientConfig, http: any HttpPort = URLSession.shared,
                openBrowser: @escaping @Sendable (URL) async -> Bool, acceptedPage: String, unreadablePage: String) {
        self.init(config: config, http: http, openBrowser: openBrowser,
                  makeRedirect: { LoopbackServer(host: Self.loopbackHost, acceptedPage: acceptedPage, unreadablePage: unreadablePage) },
                  clock: { Date() })
    }

    init(config: ClientConfig, http: any HttpPort, openBrowser: @escaping @Sendable (URL) async -> Bool,
         makeRedirect: @escaping @Sendable () -> any RedirectPort, clock: @escaping @Sendable () -> Date) {
        let oauth = OAuthClient(config: config, http: http)
        self.oauth = oauth
        self.clock = clock
        signIn = SignInClient(oauth: oauth, openBrowser: openBrowser, makeRedirect: makeRedirect, clock: clock,
                              release: { [mail] connector in mail.release(connector) })
        let flight = RefreshFlight<StoredToken>()
        self.flight = flight
        probe = ProbeClient(oauth: oauth, mail: mail, clock: clock, flight: flight)
    }

    public func adapter<P>(_ port: P.Type, for connector: Connector, _ grant: Grant, renewal: GrantRenewal) throws -> P {
        let key = ObjectIdentifier(port)
        let wantsChanges = key == ObjectIdentifier((any ChangePort).self)
        guard wantsChanges || key == ObjectIdentifier((any MailTransportPort).self) else {
            throw HubFailure.provider(Hint(text: HintEngine.unknownPortText, detail: String(describing: port)))
        }
        let state = try StoredToken(grant: grant)
        let tokens = oauth.tokens(state, clock: clock, flight: flight, renewal: renewal)
        let made: Any = wantsChanges
            ? mail.changes(for: connector.id, address: state.identity.address, name: state.identity.name,
                           endpoints: Self.endpoints, tokens: tokens)
            : mail.transport(for: connector.id, address: state.identity.address, name: state.identity.name,
                             endpoints: Self.endpoints, tokens: tokens)
        guard let typed = made as? P else { throw HubFailure.capabilityMissing(connector.id, .mail) }
        return typed
    }

    public func sockets(personal: Owner) -> [Socket] {
        [Socket(id: "socket.microsoft", provider: id, title: "offer.microsoft", capabilities: [.mail], owner: personal,
               way: .signIn)]
    }

    public func classify(_ error: any Error) -> Classification {
        MicrosoftFailureEngine.classify(error) ?? mail.classify(error)
    }
}
