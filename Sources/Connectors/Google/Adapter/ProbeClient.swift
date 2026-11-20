import Assistant
import Core
import Foundation
import Hub

struct ProbeClient: ProbePort {
    static let grantKey = "google.hint.grant"
    static let tokenKey = "google.hint.token"
    static let userInfoKey = "google.hint.userinfo"
    static let labelsKey = "google.hint.labels"
    static let unauthorizedDetail = "HTTP 401"

    let oauth: OAuthClient
    let clock: @Sendable () -> Date
    let policy: RequestPolicy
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
            return ProbeResult(account: connector.id, rejection: Self.hint(Self.tokenKey, error))
        }
        let email: String
        do {
            email = try await UserInfoClient(http: oauth.http).fetchUserInfo(accessToken: token).email
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return ProbeResult(account: connector.id, rejection: Self.hint(Self.userInfoKey, error))
        }
        let gmail = GmailClient(requests: RequestClient(http: oauth.http, tokens: tokens, product: .gmail), policy: policy)
        do {
            _ = try await gmail.listLabels()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return ProbeResult(account: email, rejection: Self.hint(Self.labelsKey, error))
        }
        return ProbeResult(account: email)
    }

    static func hint(_ text: String, _ error: any Error) -> Hint {
        let classification = GoogleFailureEngine.classify(error)
        return Hint(text: text, detail: detail(of: error, classification), kind: classification.kind,
                    original: classification.original)
    }

    private static func detail(of error: any Error, _ classification: Classification) -> String {
        switch error {
        case GoogleFailure.api: classification.detail ?? "HTTP \(classification.original.status ?? 0)"
        case GoogleFailure.notConnected: unauthorizedDetail
        default: error.localizedDescription
        }
    }
}
