import Foundation

public struct Note: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public internal(set) var body: String
    public var projectID: String?
    var color: String?
    let createdAt: Date
    public internal(set) var updatedAt: Date

    init(id: String = UUID().uuidString, body: String, projectID: String? = nil, color: String? = nil,
                createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.body = body
        self.projectID = projectID
        self.color = color
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var ref: String { String(id.prefix(6)) }
}

public struct Todo: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    var title: String
    var done: Bool
    var dueDate: Date?
    var projectID: String?
    var alarmActive: Bool
    let createdAt: Date
    var updatedAt: Date

    init(id: String = UUID().uuidString, title: String, done: Bool = false, dueDate: Date? = nil,
         projectID: String? = nil, alarmActive: Bool = false, createdAt: Date = Date(),
         updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.done = done
        self.dueDate = dueDate
        self.projectID = projectID
        self.alarmActive = alarmActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var ref: String { String(id.prefix(6)) }
}

public struct JournalEntry: Codable, Identifiable, Sendable, Equatable {
    enum Kind: String, Codable, Sendable, CaseIterable {
        case cannotRead
        case contradiction
        case missingInfo
        case other
    }

    public let id: UUID
    let timestamp: Date
    let projectID: String?
    let kind: Kind
    let text: String

    init(id: UUID = UUID(), timestamp: Date = Date(), projectID: String? = nil, kind: Kind, text: String) {
        self.id = id
        self.timestamp = timestamp
        self.projectID = projectID
        self.kind = kind
        self.text = text
    }
}
