import Hub

public struct CredentialsStore: CredentialsPort {
    static let emailName = "email"
    static let keyName = "key"
    static let userName = "user"

    private let keychain: any KeychainPort
    private let connector: Connector.ID

    public init(keychain: any KeychainPort, connector: Connector.ID) {
        self.keychain = keychain
        self.connector = connector
    }

    public func load() throws -> Credentials? {
        guard let email = try keychain.get(KeySlot(connector: connector, name: Self.emailName)), email.isEmpty == false,
              let key = try keychain.get(KeySlot(connector: connector, name: Self.keyName)), key.isEmpty == false
        else { return nil }
        let user = try keychain.get(KeySlot(connector: connector, name: Self.userName)).flatMap { Int($0) }
        return Credentials(email: email, key: key, userID: user)
    }
}
