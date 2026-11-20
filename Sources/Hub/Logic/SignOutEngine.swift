import Foundation

public enum SignOutEngine {
    @MainActor
    public static func run(setup: any SetupPort) async -> [SignOutFailure] {
        var failed: [SignOutFailure] = []
        for connector in setup.connectors {
            do { try await setup.remove(connector.id) } catch { failed.append(SignOutFailure(connector: connector.id, reason: reason(error))) }
        }
        return failed
    }

    @MainActor
    public static func retire(setup: any SetupPort) async -> [SignOutFailure] {
        var refused: [SignOutFailure] = []
        for connector in setup.connectors {
            do { try await setup.revoke(connector.id) } catch { refused.append(SignOutFailure(connector: connector.id, reason: reason(error))) }
        }
        guard refused.isEmpty else { return refused }
        return await run(setup: setup)
    }

    static func reason(_ error: any Error) -> String {
        if case KeychainFailure.status(let status) = error { return String(status) }
        let bridged = error as NSError
        return bridged.domain + " " + String(bridged.code)
    }
}
