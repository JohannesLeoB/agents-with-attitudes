import Foundation

public protocol TokenState: Equatable, Sendable {
    var accessToken: String { get }
    var refreshToken: String? { get }
    var expiresAt: Date { get }

    func renewed(by token: OAuthToken, refreshToken: String, now: Date) -> Self
}
