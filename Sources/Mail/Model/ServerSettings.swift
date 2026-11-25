import Foundation

struct ServerSettings: Codable, Equatable, Sendable {
    var host: String
    var port: Int
    var security: TransportSecurity
    var username: String

    var isComplete: Bool {
        !host.isEmpty && !username.isEmpty
    }
}
