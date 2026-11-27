import Foundation

public enum SchemeAdoptFailure: Error, Sendable {
    case unreadable(String)
    case unsaved(String)

    public var key: String {
        switch self {
        case .unreadable: "projects.folder.adoptFailed"
        case .unsaved: "projects.folder.adoptUnsaved"
        }
    }

    public var detail: String {
        switch self {
        case .unreadable(let detail), .unsaved(let detail): detail
        }
    }
}
