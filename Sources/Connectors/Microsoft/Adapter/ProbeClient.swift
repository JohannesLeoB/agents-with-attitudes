import Assistant
import Core
import Foundation
import Hub
import Mail

struct ProbeClient: ProbePort {
    static let grantKey = "microsoft.hint.grant"
    static let tokenKey = "microsoft.hint.token"

    let oauth: OAuthClient
    let mail: OAuthMailClient
    let clock: @Sendable () -> Date
    var flight = RefreshFlight<StoredToken>()

    func probe(_ connector: Connector, _ grant: Grant) async throws -> ProbeResult {
        let state: StoredToken
        do {
            state = try StoredToken(grant: grant)
        } catch {
            return ProbeResult(account: connector.id, rejection: Hint(text: Self.grantKey, detail: String(describing: error)))
        }
        let tokens = oauth.tokens(state, clock: clock, flight: flight)
        let token: String
        do {
            token = try await tokens.accessToken()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return ProbeResult(account: state.identity.address, rejection: Self.hint(error))
        }
        return try await mail.probe(
            connector: connector.id, address: state.identity.address, name: state.identity.name, endpoints: OutlookAccess.endpoints,
            token: token)
    }

    static func hint(_ error: any Error) -> Hint {
        let classification = MicrosoftFailureEngine.classify(error) ?? Classification.generic(error)
        return Hint(text: tokenKey, detail: classification.detail ?? error.localizedDescription, kind: classification.kind,
                    original: classification.original)
    }
}
