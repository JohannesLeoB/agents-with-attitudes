import Estimate
import Foundation
import Hub

public enum ToolAccess: String, Sendable, Equatable {
    case read
    case propose
    case write
}
