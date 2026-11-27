import Foundation
import Hub

public struct MessageSummary: Identifiable, Equatable, Sendable {
    public var id: String
    public var threadID: String
    public var subject: String
    public var from: String
    var fromRaw: String
    var toRaw: String
    var ccRaw: String
    var bccRaw: String
    var replyToRaw: String
    public var snippet: String
    var previewed: Bool
    public var receivedAt: Date?
    public var flags: Set<Flag>
    var folderIDs: [String]
    var attachmentCount: Int
    var attachments: [AttachmentInfo]
    public var messageIDHeader: String

    public var searchText: String {
        [subject, from, fromRaw, toRaw, ccRaw, snippet].joined(separator: " ")
    }

    public init(id: String, threadID: String = "", subject: String, from: String, fromRaw: String = "", toRaw: String = "",
                ccRaw: String = "", bccRaw: String = "", replyToRaw: String = "", snippet: String = "", previewed: Bool = false,
                receivedAt: Date? = nil, flags: Set<Flag> = [], folderIDs: [String] = [], attachmentCount: Int = 0, attachments: [AttachmentInfo] = [],
                messageIDHeader: String = "") {
        self.id = id
        self.threadID = threadID
        self.subject = subject
        self.from = from
        self.fromRaw = fromRaw
        self.toRaw = toRaw
        self.ccRaw = ccRaw
        self.bccRaw = bccRaw
        self.replyToRaw = replyToRaw
        self.snippet = snippet
        self.previewed = previewed
        self.receivedAt = receivedAt
        self.flags = flags
        self.folderIDs = folderIDs
        self.attachmentCount = attachmentCount
        self.attachments = attachments
        self.messageIDHeader = messageIDHeader
    }
}

public struct MessagePage: Equatable, Sendable {
    public var messages: [MessageSummary]
    public var nextPageToken: String?
    public var total: Int?

    public init(messages: [MessageSummary], nextPageToken: String? = nil, total: Int? = nil) {
        self.messages = messages
        self.nextPageToken = nextPageToken
        self.total = total
    }
}

public struct ListEntry: Identifiable, Equatable, Sendable {
    public var id: String { summary.id }
    public let summary: MessageSummary
    public let selected: Bool
    public let threadCount: Int
}

public enum Flag: String, Sendable, CaseIterable {
    case seen
    case flagged
    case answered
    case draft
    case deleted

    var imapName: String {
        switch self {
        case .seen: "\\Seen"
        case .flagged: "\\Flagged"
        case .answered: "\\Answered"
        case .draft: "\\Draft"
        case .deleted: "\\Deleted"
        }
    }

    init?(imapName: String) {
        guard let flag = Flag.allCases.first(where: { $0.imapName.lowercased() == imapName }) else { return nil }
        self = flag
    }
}

public struct MirrorListing: Equatable, Sendable {
    public var ids: [String]
    public var hasOlder: Bool
    public var validity: String?

    public init(ids: [String], hasOlder: Bool, validity: String? = nil) {
        self.ids = ids
        self.hasOlder = hasOlder
        self.validity = validity
    }
}

public struct FlagRefresh: Equatable, Sendable {
    public var flags: [String: Set<Flag>]
    public var cursor: String?

    public init(flags: [String: Set<Flag>], cursor: String? = nil) {
        self.flags = flags
        self.cursor = cursor
    }
}

public struct SyncProgress: Equatable, Sendable {
    public var done: Int
    public var total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }
}

public struct SearchPage: Equatable, Sendable {
    var messages: [MessageSummary]
    var continuation: SearchContinuation?
    var skipped: [String]
    var total: Int?

    init(messages: [MessageSummary], continuation: SearchContinuation? = nil, skipped: [String] = [], total: Int? = nil) {
        self.messages = messages
        self.continuation = continuation
        self.skipped = skipped
        self.total = total
    }
}

public struct SearchContinuation: Equatable, Sendable {
    var tokens: [String: String]
}

struct MailOffering: Equatable, Sendable {
    var ranges: [MailboxRange]
    var everywhere: Bool
}
