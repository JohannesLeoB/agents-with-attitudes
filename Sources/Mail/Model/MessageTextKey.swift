import Foundation
import Hub

enum MessageTextKey: String, Sendable {
    case offline = "mail.hint.offline"
    case rejected = "mail.hint.rejected"
    case failed = "mail.hint.failed"
    case mirrorRefused = "mail.hint.mirrorRefused"
    case notConnected = "mail.hint.notConnected"
    case noConnector = "mail.hint.noConnector"
    case capabilityMissing = "mail.hint.capabilityMissing"
    case tooLarge = "mail.notice.tooLarge.title"
    case mailboxFull = "mail.hint.mailboxFull"
}
