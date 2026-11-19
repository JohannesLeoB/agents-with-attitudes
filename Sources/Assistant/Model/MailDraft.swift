import Foundation

public struct MailDraft: Codable, Sendable, Equatable {
    public var to: String?
    public var cc: String?
    public var bcc: String?
    public var subject: String
    public var body: String

    init(to: String? = nil, cc: String? = nil, bcc: String? = nil, subject: String, body: String) {
        self.to = to
        self.cc = cc
        self.bcc = bcc
        self.subject = subject
        self.body = body
    }
}
