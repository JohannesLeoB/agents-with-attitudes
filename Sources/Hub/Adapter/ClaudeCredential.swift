import Core
import Foundation

@MainActor
public final class ClaudeCredential {
    public static let provider = "claude"

    private let setup: any SetupPort
    private let keychain: any KeychainPort

    public init(setup: any SetupPort, keychain: any KeychainPort) {
        self.setup = setup
        self.keychain = keychain
    }

    public func current() -> ClaudeKey? {
        guard let connector = setup.connectors.first(where: { $0.provider == Self.provider && $0.state.isConnected }),
              let key = read(connector.id, "key"), !key.isEmpty else { return nil }
        let model = read(connector.id, "model") ?? ""
        return ClaudeKey(apiKey: key, model: model.isEmpty ? nil : model)
    }

    private func read(_ connector: Connector.ID, _ name: String) -> String? {
        do {
            return try keychain.get(KeySlot(connector: connector, name: name))
        } catch {
            Log.failure("KeySlotUnreadable", detail: String(describing: error))
            return nil
        }
    }
}
