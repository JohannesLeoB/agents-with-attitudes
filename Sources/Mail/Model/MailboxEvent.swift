import Foundation
import Hub

public enum MailboxEvent: Equatable, Sendable {
    case accountsChanged
    case foldersChanged(Connector.ID)
    case messagesChanged(Connector.ID, folder: String)
    case mailArrived(Connector.ID, count: Int)
    case outboxChanged
    case progress(Connector.ID, folder: String)
    case refused(Connector.ID, folder: String)
    case syncFailed(Connector.ID, Hint)
    case syncFinished(Connector.ID)
    case sentCopyFailed(Connector.ID, Hint)
}
