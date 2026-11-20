import Core
import Foundation

public enum LinkNote: Equatable, Sendable {
    case checked(Date)
    case failed(at: Date?, lastOK: Date?)
    case signingIn
    case working(capability: Capability, done: Int, total: Int)
}
