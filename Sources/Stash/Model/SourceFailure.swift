import Foundation

public enum SourceFailure: Error, Equatable, Sendable {
    case notConnected
    case offline
    case rateLimited(seconds: Int)
    case denied
    case notFound
    case scopeMissing
    case unreadable(String)
}
