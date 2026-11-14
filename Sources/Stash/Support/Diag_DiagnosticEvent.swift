import Foundation

struct DiagnosticEvent: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case screen
        case action
        case error
        case state
    }

    let time: Date
    let session: String
    let kind: Kind
    let id: String
    let code: String?

    init(time: Date, session: String, kind: Kind, id: String, code: String? = nil) {
        self.time = time
        self.session = session
        self.kind = kind
        self.id = id
        self.code = code
    }
}
