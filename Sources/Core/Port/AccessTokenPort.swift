public protocol AccessTokenPort: Sendable {
    func accessToken() async throws -> String
}
