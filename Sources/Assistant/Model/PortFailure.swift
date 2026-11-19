public enum PortFailure: Error, Equatable, Sendable {
    case notConnected
    case failed(String)

    public var detail: String {
        switch self {
        case .notConnected: ""
        case .failed(let message): message
        }
    }
}

extension PortFailure {
    public static func detail(of error: any Error) -> String {
        (error as? PortFailure)?.detail ?? error.localizedDescription
    }
}

enum ClaudeFailure: Error, Sendable, Equatable {
    case notConnected
    case invalidResponse
    case httpError(Int)
    case decodingFailed
    case rateLimited(retryAfter: Int?)
    case overloaded
    case streamInterrupted
    case noModel
}

public enum EarthFileFailure: Error, Equatable, Sendable {
    case outside(String)
    case missing(String)
    case folder(String)
    case unreadable(String)
    case unmatched(String)
    case ambiguous(String, Int)
    case badPattern(String)
    case failed(String)
    case closed(String)
}
