import Foundation

public struct ClickUpTask: Identifiable, Equatable, Sendable {
    public var id: String
    var name: String
    var status: String
    var dueDate: Date?
    var assignee: String?
    var isUrgent: Bool

    init(id: String, name: String, status: String, dueDate: Date? = nil, assignee: String? = nil, isUrgent: Bool = false) {
        self.id = id
        self.name = name
        self.status = status
        self.dueDate = dueDate
        self.assignee = assignee
        self.isUrgent = isUrgent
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
