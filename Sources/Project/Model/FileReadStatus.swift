import Foundation

public enum FileReadStatus: String, Hashable, Sendable {
    case loaded
    case cloud
    case unreadable
}
