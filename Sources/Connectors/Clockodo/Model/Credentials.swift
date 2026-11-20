public struct Credentials: Equatable, Sendable {
    public var email: String
    public var key: String
    public var userID: Int?

    public init(email: String, key: String, userID: Int? = nil) {
        self.email = email
        self.key = key
        self.userID = userID
    }
}
