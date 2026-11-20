import Core
import Foundation
import Hub

struct StoredToken: TokenState {
    static let accessKey = "accessToken"
    static let refreshKey = "refreshToken"
    static let expiryKey = "expiresAt"
    static let defaultLifetime = 3600

    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date

    init(accessToken: String, refreshToken: String?, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    init(grant: Grant) throws {
        guard let access = grant.values[Self.accessKey], !access.isEmpty else {
            throw SignInFailure.grantIncomplete(Self.accessKey)
        }
        guard let expiry = grant.values[Self.expiryKey].flatMap(TimeInterval.init) else {
            throw SignInFailure.grantIncomplete(Self.expiryKey)
        }
        self.init(accessToken: access, refreshToken: grant.values[Self.refreshKey],
                  expiresAt: Date(timeIntervalSince1970: expiry))
    }

    init(token: OAuthToken, previousRefresh: String?, now: Date) {
        self.init(accessToken: token.accessToken, refreshToken: token.refreshToken ?? previousRefresh,
                  expiresAt: now.addingTimeInterval(TimeInterval(token.expiresIn ?? Self.defaultLifetime)))
    }

    func renewed(by token: OAuthToken, refreshToken: String, now: Date) -> StoredToken {
        StoredToken(token: token, previousRefresh: refreshToken, now: now)
    }

    var grant: Grant {
        var values = [Self.accessKey: accessToken, Self.expiryKey: String(expiresAt.timeIntervalSince1970)]
        if let refreshToken { values[Self.refreshKey] = refreshToken }
        return Grant(values: values)
    }
}
