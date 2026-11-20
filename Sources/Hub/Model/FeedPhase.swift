import Foundation

public enum FeedPhase: Equatable, Sendable {
    case empty
    case loading
    case current(since: Date)
    case disturbed(Hint)
}
