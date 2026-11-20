import Foundation
import Hub

enum IncomingProtocol: String, Codable, Sendable, CaseIterable {
    case imap
    case pop3
}
