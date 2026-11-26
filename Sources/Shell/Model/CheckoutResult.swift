public struct CheckoutResult {
    public let taken: Int
    public let undo: (@MainActor () -> Void)?

    public init(taken: Int, undo: (@MainActor () -> Void)? = nil) {
        self.taken = taken
        self.undo = undo
    }
}
