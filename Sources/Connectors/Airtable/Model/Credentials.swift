public struct Credentials: Equatable, Sendable {
    public var token: String
    var baseID: String

    public init(token: String, baseID: String) {
        self.token = token
        self.baseID = baseID
    }
}
