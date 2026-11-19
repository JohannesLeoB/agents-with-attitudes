import Foundation
import Hub
import Shell

public enum FolderRole: String, Sendable, CaseIterable {
    case inbox
    case sent
    case drafts
    case trash
    case spam
    case archive
    case starred
    case outbox
    case later
    case all
    case other

    public var nameKey: String {
        switch self {
        case .outbox: "mail.folder.outbox"
        case .later: "mail.later.folder"
        default: "mail.role." + rawValue
        }
    }
}

public struct Folder: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var role: FolderRole

    public static let outboxID = "local:outbox"
    public static let laterID = "local:later"
    public static let starredID = "local:starred"

    public var isLocal: Bool { Self.isLocal(id) }

    public static func isLocal(_ id: String) -> Bool { id.hasPrefix("local:") }

    public static func queues(_ id: String?) -> Bool { id == outboxID || id == laterID }

    public init(id: String, name: String, role: FolderRole = .other) {
        self.id = id
        self.name = name
        self.role = role
    }
}

public struct FolderEntry: Identifiable, Equatable, Sendable {
    public var id: String { folder.id }
    public let folder: Folder
    public let glyph: Icon
    public let count: Int
    public let selected: Bool
    public let attention: Bool
}

public struct LabelText: Equatable, Sendable {
    public let key: String?
    public let text: String

    public func resolved(_ localized: (String) -> String) -> String {
        key.map(localized) ?? text
    }
}

public enum EmptyKind: Equatable, Sendable {
    case loading(progress: SyncProgress?)
    case notConnected
    case failed(lastLoaded: Date?)
    case noResults(query: String, folder: LabelText)
    case noFilterMatch
    case empty(folder: LabelText)
}

public struct FolderCount: Equatable, Sendable {
    public var unseen: Int
    public var total: Int

    public init(unseen: Int, total: Int) {
        self.unseen = unseen
        self.total = total
    }
}
