import Foundation

public struct ClickUpTask: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var status: String
    public var dueDate: Date?
    public var assignee: String?
    public var isUrgent: Bool
    public var url: URL?
    public var milestone: Bool

    init(id: String, name: String, status: String, dueDate: Date? = nil, assignee: String? = nil, isUrgent: Bool = false,
         url: URL? = nil, milestone: Bool = false) {
        self.id = id
        self.name = name
        self.status = status
        self.dueDate = dueDate
        self.assignee = assignee
        self.isUrgent = isUrgent
        self.url = url
        self.milestone = milestone
    }
}

public struct ClickUpList: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var place: String

    init(id: String, name: String, place: String) {
        self.id = id
        self.name = name
        self.place = place
    }
}

public enum Priority: String, CaseIterable, Sendable, Equatable {
    case urgent
    case high
    case normal
    case low

    var nativeValue: Int {
        switch self {
        case .urgent: 1
        case .high: 2
        case .normal: 3
        case .low: 4
        }
    }
}

public struct Member: Identifiable, Equatable, Sendable {
    public var id: String
    var username: String

    init(id: String, username: String) {
        self.id = id
        self.username = username
    }
}

enum ClickUpFailure: Error, Equatable, Sendable {
    case notConnected
    case invalidResponse
    case http(Int)
    case decoding

    var detail: String {
        switch self {
        case .notConnected: "notConnected"
        case .invalidResponse: "invalidResponse"
        case .http(let code): "http \(code)"
        case .decoding: "decoding"
        }
    }
}
