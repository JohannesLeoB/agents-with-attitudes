import Foundation
import Hub

struct ServerTemplate: Equatable, Sendable {
    let host: String
    let port: Int?
    let security: TransportSecurity

    init(host: String = "", port: Int? = nil, security: TransportSecurity = .ssl) {
        self.host = host
        self.port = port
        self.security = security
    }
}
