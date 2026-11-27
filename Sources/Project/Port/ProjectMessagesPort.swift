import Foundation

public struct ProjectMail: Identifiable, Hashable, Sendable {
    public let id: String
    public let subject: String
    public let sender: String
    public let received: Date?

    public init(id: String, subject: String, sender: String, received: Date?) {
        self.id = id
        self.subject = subject
        self.sender = sender
        self.received = received
    }
}

public struct ProjectEvent: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let start: Date?
    public let allDay: Bool
    public let place: String?
    public let url: URL?

    public init(id: String, title: String, start: Date?, allDay: Bool, place: String?, url: URL?) {
        self.id = id
        self.title = title
        self.start = start
        self.allDay = allDay
        self.place = place
        self.url = url
    }
}

@MainActor
public protocol ProjectMessagesPort: AnyObject {
    var hasMail: Bool { get }
    var hasCalendar: Bool { get }
    func mails(matching terms: [String]) async -> [ProjectMail]
    func events(matching terms: [String]) async throws -> [ProjectEvent]
}
