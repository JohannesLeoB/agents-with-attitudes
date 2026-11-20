import Foundation

enum SetupEngine {
    static func connector(id: String, socket: Socket) -> Connector {
        Connector(id: id, provider: socket.provider, capabilities: socket.capabilities, owner: socket.owner, title: socket.title)
    }

    static func existing(socket: Socket, account: String, in connectors: [Connector]) -> Connector? {
        let address = normalized(account)
        return connectors.first { connector in
            guard normalized(connector.account) == address else { return false }
            if socket.capabilities.contains(.mail), connector.capabilities.contains(.mail) { return true }
            return connector.provider == socket.provider
        }
    }

    static func normalized(_ account: String) -> String {
        account.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func differs(_ expected: String, from account: String) -> Bool {
        let wanted = normalized(expected)
        return !wanted.isEmpty && wanted != normalized(account)
    }

    static func sorted(_ grant: Grant) -> [(key: String, value: String)] {
        grant.values.sorted { $0.key < $1.key }
    }

    static func keychainFailure(_ error: any Error) -> SetupFailure {
        if case KeychainFailure.status(let status) = error { return .keychain(status) }
        return .keychain(-1)
    }
}
