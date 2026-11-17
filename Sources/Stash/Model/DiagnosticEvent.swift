import Foundation

public struct DiagnosticEvent: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case screen
        case action
        case error
        case state
    }

    public let time: Date
    public let session: String
    public let kind: Kind
    public let id: String
    public let code: String?

    public init(time: Date, session: String, kind: Kind, id: String, code: String? = nil) {
        self.time = time
        self.session = session
        self.kind = kind
        self.id = id
        self.code = code
    }
}
