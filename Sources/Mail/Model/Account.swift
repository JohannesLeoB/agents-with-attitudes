import Foundation
import Hub

struct Account: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var displayName: String
    var address: String
    var incoming: ServerSettings
    var outgoing: ServerSettings
    var incomingProtocol: IncomingProtocol

    init(id: String, displayName: String, address: String, incoming: ServerSettings, outgoing: ServerSettings,
         incomingProtocol: IncomingProtocol = .imap) {
        self.id = id
        self.displayName = displayName
        self.address = address
        self.incoming = incoming
        self.outgoing = outgoing
        self.incomingProtocol = incomingProtocol
    }
}
