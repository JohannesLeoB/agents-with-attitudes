import Foundation

public struct CheckoutResult {
    public let taken: Int
    public let made: [URL]
    public let failure: (any Error)?
    public let undo: (@MainActor () -> Void)?

    public init(taken: Int, made: [URL] = [], failure: (any Error)? = nil, undo: (@MainActor () -> Void)? = nil) {
        self.taken = taken
        self.made = made
        self.failure = failure
        self.undo = undo
    }
}
