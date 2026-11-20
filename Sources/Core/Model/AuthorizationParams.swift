import Foundation

public struct AuthorizationParams: Sendable {
    public let url: URL
    public let pkce: PkceChallenge
    public let state: String

    public init(url: URL, pkce: PkceChallenge, state: String) {
        self.url = url
        self.pkce = pkce
        self.state = state
    }
}
