import Foundation
import Hub
import Shell

public enum InboxFilter: Equatable, Sendable, CaseIterable {
    case all
    case unread
    case attachments

    func matches(_ summary: MessageSummary) -> Bool {
        switch self {
        case .all: true
        case .unread: !summary.flags.contains(.seen)
        case .attachments: summary.attachmentCount > 0
        }
    }
}

public enum SearchScope: Equatable, Sendable {
    case here
    case all
}

enum MoveTarget: Equatable {
    case archive
    case trash
    case spam
}

public enum BulkAction: Equatable, Sendable {
    case read
    case archive
    case trash
}
