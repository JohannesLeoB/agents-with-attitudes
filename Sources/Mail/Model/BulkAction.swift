import Foundation
import Hub
import Shell

public enum BulkAction: Equatable, Sendable {
    case read
    case archive
    case trash
}
