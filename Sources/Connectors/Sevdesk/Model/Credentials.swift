import Assistant
import Core
import Foundation
import GRDB
import Hub
import Storage

public struct Credentials: Equatable, Sendable {
    public var token: String

    public init(token: String) {
        self.token = token
    }
}
