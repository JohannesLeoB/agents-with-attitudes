
public struct SignOutFailure: Equatable, Sendable {
    public let connector: Connector.ID
    public let reason: String
}
