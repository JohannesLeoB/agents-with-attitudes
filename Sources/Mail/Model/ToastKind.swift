import Foundation
import Hub
import Shell

public enum ToastKind: Equatable, Sendable {
    case archived
    case trashed
    case moved
    case inTrash
    case purged
    case draftSaved
    case inOutbox
    case notSentInDrafts
    case outboxSent
    case recipientMissing
    case subjectMissing
    case addressCopied
    case projectSaved(String)
    case attachmentCopied(String)
    case projectSaveFailed
    case pdfSaved
    case pdfFailed
    case contactSaved(String)
    case contactExists(String)
    case contactRemoved
    case contactsUnsaved
    case contactsUnreadable
    case bulkRead(count: Int, read: Bool)
    case bulkArchived(count: Int)
    case bulkTrashed(count: Int)
    case olderFailed
    case moreFailed
    case archiveFailed
    case moveFailed
    case deleteFailed
    case flagFailed
    case readFailed
    case attachmentFailed
    case threadFailed
    case draftFailed
    case quoteIncomplete
    case searchPartial
    case mirrorRefused
    case planned(Date)
    case inDrafts
    case unsubscribed(String)
    case sentCopyFailed(full: Bool)
    case discardBusy
    case templateUnreadable

    public var key: String {
        switch self {
        case .archived: "mail.toast.archived"
        case .trashed: "mail.toast.trashed"
        case .moved: "mail.toast.moved"
        case .inTrash: "mail.toast.inTrash"
        case .purged: "mail.toast.purged"
        case .draftSaved: "mail.toast.draftSaved"
        case .inOutbox: "mail.draft.outbox"
        case .notSentInDrafts: "mail.toast.notSentInDrafts"
        case .outboxSent: "mail.outbox.toast.sent"
        case .recipientMissing: "mail.toast.recipientMissing"
        case .subjectMissing: "mail.toast.subjectMissing"
        case .addressCopied: "mail.toast.addressCopied"
        case .projectSaved: "mail.toast.projectSaved"
        case .attachmentCopied: "mail.toast.attachmentCopied"
        case .projectSaveFailed: "mail.failure.projectSave"
        case .pdfSaved: "mail.toast.pdfSaved"
        case .pdfFailed: "mail.failure.pdf"
        case .contactSaved: "mail.toast.contactSaved"
        case .contactExists: "mail.toast.contactExists"
        case .contactRemoved: "mail.toast.contactRemoved"
        case .contactsUnsaved: "mail.failure.contactsUnsaved"
        case .contactsUnreadable: "mail.failure.contactsUnreadable"
        case .bulkRead(_, let read): read ? "mail.toast.bulkRead.read" : "mail.toast.bulkRead.unread"
        case .bulkArchived: "mail.toast.bulkArchived"
        case .bulkTrashed: "mail.toast.bulkTrashed"
        case .olderFailed: "mail.toast.olderFailed"
        case .moreFailed: "mail.toast.moreFailed"
        case .archiveFailed: "mail.failure.archive"
        case .moveFailed: "mail.failure.move"
        case .deleteFailed: "mail.failure.delete"
        case .flagFailed: "mail.failure.flag"
        case .readFailed: "mail.failure.read"
        case .attachmentFailed: "mail.failure.attachment"
        case .threadFailed: "mail.failure.thread"
        case .draftFailed: "mail.failure.draft"
        case .quoteIncomplete: "mail.failure.quote"
        case .searchPartial: "mail.toast.searchPartial"
        case .mirrorRefused: "mail.hint.mirrorRefused"
        case .planned: "mail.later.planned"
        case .inDrafts: "mail.toast.inDrafts"
        case .unsubscribed: "mail.toast.unsubscribed"
        case .sentCopyFailed(let full): full ? "mail.failure.sentCopy.full" : "mail.failure.sentCopy"
        case .discardBusy: "mail.failure.discardBusy"
        case .templateUnreadable: "mail.failure.template"
        }
    }

    public var failed: Bool {
        switch self {
        case .olderFailed, .moreFailed, .archiveFailed, .moveFailed, .deleteFailed, .flagFailed, .readFailed, .attachmentFailed,
             .threadFailed, .draftFailed, .quoteIncomplete, .projectSaveFailed, .pdfFailed, .notSentInDrafts, .sentCopyFailed, .discardBusy, .contactsUnsaved,
             .contactsUnreadable, .templateUnreadable: true
        default: false
        }
    }

    public var retryKey: String {
        self == .notSentInDrafts ? "mail.draft.failed.act" : "shell.action.retry"
    }

    public var name: String? {
        switch self {
        case .contactSaved(let name), .contactExists(let name), .projectSaved(let name), .attachmentCopied(let name),
             .unsubscribed(let name): name
        default: nil
        }
    }

    public var date: Date? {
        if case .planned(let date) = self { return date }
        return nil
    }

    public var count: Int? {
        switch self {
        case .bulkRead(let count, _), .bulkArchived(let count), .bulkTrashed(let count): count
        default: nil
        }
    }
}

public struct Toast: Equatable, Sendable {
    public let serial: Int
    public let kind: ToastKind
    public let undoable: Bool
    public let retries: Bool
    public var lasts: Duration?
}
