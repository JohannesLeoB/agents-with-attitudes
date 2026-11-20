import Foundation
import Hub

enum ConnectionFailure: Error, Equatable, Sendable {
    case missing(String)
    case invalidAddress(String)
    case invalidPort(field: String, value: String)
    case invalidSecurity(field: String, value: String)
    case insecure(field: String)
    case invalidProtocol(String)
}
