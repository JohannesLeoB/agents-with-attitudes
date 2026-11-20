import Foundation

public struct Credentials: Equatable, Sendable {
    public var token: String

    public init(token: String) {
        self.token = token
    }
}
