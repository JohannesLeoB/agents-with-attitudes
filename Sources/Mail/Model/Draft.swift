import Core
import Foundation
import Hub

public struct Draft: Codable, Sendable, Equatable {
    public var to: String?
    var cc: String?
    var bcc: String?
    public var subject: String
    public var body: String
    public var attachments: [Attachment]
    public var inReplyTo: String?
    public var threadID: String?
    public var bodyHTML: String?
    var messageID: String?
    public var receiptTo: String?
    public var from: Participant?
    public internal(set) var signed: String?
    var signatureOff = false

    public init(to: String? = nil, cc: String? = nil, bcc: String? = nil, subject: String, body: String,
                attachments: [Attachment] = [], inReplyTo: String? = nil, threadID: String? = nil,
                bodyHTML: String? = nil, messageID: String? = nil, receiptTo: String? = nil, from: Participant? = nil,
                signed: String? = nil, signatureOff: Bool = false) {
        self.to = to
        self.cc = cc
        self.bcc = bcc
        self.subject = subject
        self.body = body
        self.attachments = attachments
        self.inReplyTo = inReplyTo
        self.threadID = threadID
        self.bodyHTML = bodyHTML
        self.messageID = messageID
        self.receiptTo = receiptTo
        self.from = from
        self.signed = signed
        self.signatureOff = signatureOff
    }

    private enum CodingKeys: String, CodingKey {
        case to, cc, bcc, subject, body, attachments, inReplyTo, threadID, bodyHTML, messageID, receiptTo, from, signed, signatureOff
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        to = try container.decodeIfPresent(String.self, forKey: .to)
        cc = try container.decodeIfPresent(String.self, forKey: .cc)
        bcc = try container.decodeIfPresent(String.self, forKey: .bcc)
        subject = try container.decode(String.self, forKey: .subject)
        body = try container.decode(String.self, forKey: .body)
        attachments = try container.decodeIfPresent([Attachment].self, forKey: .attachments) ?? []
        inReplyTo = try container.decodeIfPresent(String.self, forKey: .inReplyTo)
        threadID = try container.decodeIfPresent(String.self, forKey: .threadID)
        bodyHTML = try container.decodeIfPresent(String.self, forKey: .bodyHTML)
        messageID = try container.decodeIfPresent(String.self, forKey: .messageID)
        receiptTo = try container.decodeIfPresent(String.self, forKey: .receiptTo)
        from = try container.decodeIfPresent(Participant.self, forKey: .from)
        signed = try container.decodeIfPresent(String.self, forKey: .signed)
        signatureOff = try container.decodeIfPresent(Bool.self, forKey: .signatureOff) ?? false
    }
}

public struct StoredDraft: Equatable, Sendable {
    public var id: String
    public var draft: Draft

    public init(id: String, draft: Draft) {
        self.id = id
        self.draft = draft
    }
}

extension Draft {
    var unsignedBody: String {
        guard let signed else { return body }
        return SignatureEngine.removed(signed, from: body) ?? body
    }

    mutating func resign(to signature: MailboxSignature?, explicit: Bool = false) {
        let target = signatureOff || !(explicit || signature?.onCompose == true) ? nil : signature?.block
        guard target != signed else { return }
        if let signed {
            let next: String?
            var nextHTML = bodyHTML
            if let target {
                next = SignatureEngine.replaced(signed, with: target, in: body)
                nextHTML = bodyHTML.flatMap { SignatureEngine.htmlReplaced(signed, with: target, in: $0) }
            } else {
                next = SignatureEngine.removed(signed, from: body)
                nextHTML = bodyHTML.flatMap { SignatureEngine.htmlRemoved(signed, from: $0) }
            }
            guard let next, bodyHTML == nil || nextHTML != nil else { return }
            body = next
            bodyHTML = nextHTML
        } else if let target {
            body = SignatureEngine.inserted(target, into: body, aboveQuote: signature?.aboveQuote ?? false)
            bodyHTML = bodyHTML.map { SignatureEngine.htmlInserted(target, into: $0) }
        }
        signed = target
    }
}

public struct SavedDraft: Equatable, Sendable {
    public var id: String
    public var mirrorID: String
    public var leftover: String?

    public init(id: String, mirrorID: String? = nil, leftover: String? = nil) {
        self.id = id
        self.mirrorID = mirrorID ?? id
        self.leftover = leftover
    }
}

public struct KeptDraft: Equatable, Sendable {
    public var id: UUID
    public var connector: Connector.ID
    public var draft: Draft
    public var remoteID: String?
    public var mirrorID: String?
    public var updatedAt: Date

    public init(id: UUID, connector: Connector.ID, draft: Draft, remoteID: String?, mirrorID: String?, updatedAt: Date) {
        self.id = id
        self.connector = connector
        self.draft = draft
        self.remoteID = remoteID
        self.mirrorID = mirrorID
        self.updatedAt = updatedAt
    }
}

public struct OpenDraft: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var connector: Connector.ID
    public var draft: Draft
    public var state: DraftState
    public var outboxID: OutboxItem.ID?
    public var remoteID: String?
    public var mirrorID: String?
    public var saveFailure: Hint?
    public var tooLarge = false

    public func people(_ field: RecipientField) -> [Participant] {
        switch field {
        case .to: RecipientEngine.parse(draft.to)
        case .cc: RecipientEngine.parse(draft.cc)
        case .bcc: RecipientEngine.parse(draft.bcc)
        }
    }

    public var addressees: [Participant] {
        for field in RecipientField.allCases {
            let found = people(field)
            if !found.isEmpty { return found }
        }
        return []
    }

    public var canSend: Bool {
        switch state {
        case .sending, .queuedInOutbox, .sent: return false
        default: break
        }
        return RecipientField.allCases.contains { !people($0).isEmpty } && !draft.subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var needsGrant: Bool {
        guard case .sendFailed(let hint) = state else { return false }
        return Self.asksSignIn(hint)
    }

    public var saveNeedsSignIn: Bool {
        saveFailure.map(Self.asksSignIn) ?? false
    }

    public var saveFailureReason: SaveFailureReason? {
        guard let hint = saveFailure else { return nil }
        if Self.asksSignIn(hint) { return .signIn }
        if hint.text == MessageTextKey.mailboxFull.rawValue { return .mailboxFull }
        if hint.kind == .rejected { return .rejected(reply: hint.original?.text) }
        return .unreachable
    }

    private static func asksSignIn(_ hint: Hint) -> Bool {
        hint.kind == .signIn || hint.text == Hint.signInExpiredText
    }

    public var failedToSend: Bool {
        if case .sendFailed = state { return !needsGrant }
        return false
    }

    public var status: DraftStatus? {
        switch state {
        case .sending: return .sending
        case .queuedInOutbox: return .outbox
        case .saving: return .saving
        case .saved: return .saved
        default: break
        }
        if tooLarge { return .tooLarge }
        if failedToSend { return .sendFailed }
        return saveFailure == nil ? nil : .notSaved
    }
}

public enum DraftState: Equatable, Sendable {
    case idle
    case edited
    case saving
    case saved(Date)
    case sending
    case sent
    case sendFailed(Hint)
    case queuedInOutbox
}

public enum DraftStatus: Equatable, Sendable {
    case saving
    case saved
    case sending
    case outbox
    case sendFailed
    case notSaved
    case tooLarge

    public var key: String {
        switch self {
        case .saving: "mail.draft.saving"
        case .saved: "mail.draft.saved"
        case .sending: "mail.outbox.state.sending"
        case .outbox: "mail.draft.outbox"
        case .sendFailed: "mail.draft.sendFailed"
        case .notSaved: "mail.draft.notSaved"
        case .tooLarge: "mail.draft.tooLarge"
        }
    }

    public var failed: Bool { self == .sendFailed || self == .notSaved || self == .tooLarge }
}

public enum SaveFailureReason: Equatable, Sendable {
    case signIn
    case mailboxFull
    case rejected(reply: String?)
    case unreachable

    public var key: String {
        switch self {
        case .signIn: "mail.draft.saveFailed.auth"
        case .mailboxFull: "mail.draft.saveFailed.full"
        case .rejected(let reply): reply?.isEmpty == false ? "mail.draft.saveFailed.rejected" : "mail.draft.saveFailed.refused"
        case .unreachable: "mail.draft.saveFailed.server"
        }
    }
}
