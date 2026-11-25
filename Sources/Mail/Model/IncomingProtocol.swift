import Foundation

enum IncomingProtocol: String, Codable, Sendable, CaseIterable {
    case imap
    case pop3
}
