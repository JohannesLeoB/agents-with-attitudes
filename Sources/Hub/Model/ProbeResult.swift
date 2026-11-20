import Core
import Foundation

public struct ProbeResult: Equatable, Sendable {
    public var account: String
    public var rejection: Hint?

    public init(account: String, rejection: Hint? = nil) {
        self.account = account
        self.rejection = rejection
    }
}
