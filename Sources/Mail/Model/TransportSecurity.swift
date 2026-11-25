import Foundation

enum TransportSecurity: String, Codable, Sendable, CaseIterable {
    case none
    case ssl
    case starttls
}
