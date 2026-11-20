import Foundation
import Hub

public enum MailFailure: Error, Equatable, Sendable {
    case folderNotFound(String)
    case accountIncomplete(String)
    case connectionFailed(String)
    case connectionClosed
    case timeout
    case tlsUnavailable
    case credentialsMissing
    case unsupportedAuthentication(String)
    case unsupportedCapability(String)
    case authenticationRejected(String)
    case serverRejected(String)
    case smtpRejected(Int, String)
    case recipientRejected(String, Int, String)
    case malformedResponse(String)
    case messageNotFound(String)
    case invalidMessageID(String)
    case invalidRecipient(String)
    case noRecipients
}
