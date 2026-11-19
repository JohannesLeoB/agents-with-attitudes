import Hub

public struct CredentialsStore: CredentialsPort {
    static let tokenName = "token"

    private let keychain: any KeychainPort
    private let connector: Connector.ID

    public init(keychain: any KeychainPort, connector: Connector.ID) {
        self.keychain = keychain
        self.connector = connector
    }

    public func load() throws -> Credentials? {
        guard let token = try keychain.get(KeySlot(connector: connector, name: Self.tokenName)), token.isEmpty == false else {
            return nil
        }
        return Credentials(token: token)
    }
}

public struct Credentials: Equatable, Sendable {
    public var token: String

    public init(token: String) {
        self.token = token
    }
}
