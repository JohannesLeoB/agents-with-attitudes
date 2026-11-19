public enum TableFailure: Error, Equatable, Sendable {
    case notConnected
    case offline
    case rateLimited(seconds: Int)
    case denied
    case notFound
    case scopeMissing(String)
    case unreadable(String)
    case http(Int)
    case missingFiles(Int)
}
