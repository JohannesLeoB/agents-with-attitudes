import Core
import Foundation

public enum SourceFailure: Error, Equatable, Sendable {
    case notConnected
    case offline
    case rateLimited(seconds: Int)
    case denied
    case notFound
    case scopeMissing
    case unreadable(String)
    case missingFiles(Int)
    case unapplied
    case unsaved(String)

    public var key: String {
        switch self {
        case .notConnected: "stash.source.failure.notConnected"
        case .offline: "stash.source.failure.offline"
        case .rateLimited: "stash.source.failure.rateLimited"
        case .denied: "stash.source.failure.denied"
        case .notFound: "stash.source.failure.notFound"
        case .scopeMissing: "stash.source.failure.scopeMissing"
        case .unreadable: "stash.source.failure.unreadable"
        case .missingFiles: "stash.source.failure.files"
        case .unapplied: "stash.source.failure.unapplied"
        case .unsaved: "stash.source.failure.unsaved"
        }
    }

    public var arguments: [String] {
        switch self {
        case .rateLimited(let seconds): [String(seconds)]
        case .unreadable(let detail), .unsaved(let detail): [detail]
        case .missingFiles(let count): [String(count)]
        default: []
        }
    }
}
