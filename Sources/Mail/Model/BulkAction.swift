import Foundation

public enum BulkAction: Equatable, Sendable {
    case read
    case archive
    case trash
}
