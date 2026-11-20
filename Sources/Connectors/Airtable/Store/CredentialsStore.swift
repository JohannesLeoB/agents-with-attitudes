import Hub

public struct CredentialsStore: CredentialsPort {
    static let tokenName = "token"
    static let baseName = "base"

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
        let base = try keychain.get(KeySlot(connector: connector, name: Self.baseName)) ?? ""
        return Credentials(token: token, baseID: base)
    }
}
