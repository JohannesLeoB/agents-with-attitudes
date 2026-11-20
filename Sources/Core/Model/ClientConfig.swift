public struct ClientConfig: Equatable, Sendable {
    public let clientID: String
    public let clientSecret: String

    public init(clientID: String, clientSecret: String = "") {
        self.clientID = clientID
        self.clientSecret = clientSecret
    }
}
