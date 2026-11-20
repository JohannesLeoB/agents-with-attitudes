import Foundation

public struct MailDraft: Codable, Sendable, Equatable {
    public var to: String?
    public var subject: String
    public var body: String

    init(to: String? = nil, subject: String, body: String) {
        self.to = to
        self.subject = subject
        self.body = body
    }
}
