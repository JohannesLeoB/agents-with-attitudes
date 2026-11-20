public struct OAuthToken: Decodable, Equatable, Sendable {
    public var accessToken: String
    public var expiresIn: Int?
    public var refreshToken: String?
    public var idToken: String?

    public init(accessToken: String, expiresIn: Int? = nil, refreshToken: String? = nil, idToken: String? = nil) {
        self.accessToken = accessToken
        self.expiresIn = expiresIn
        self.refreshToken = refreshToken
        self.idToken = idToken
    }

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case idToken = "id_token"
    }
}
