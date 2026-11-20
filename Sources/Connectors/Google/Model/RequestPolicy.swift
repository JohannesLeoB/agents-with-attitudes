struct RequestPolicy: Equatable, Sendable {
    static let standard = RequestPolicy()

    var maxConcurrentDetails: Int
    var maxAttempts: Int
    var firstDelay: Duration

    init(maxConcurrentDetails: Int = 4, maxAttempts: Int = 3, firstDelay: Duration = .seconds(1)) {
        self.maxConcurrentDetails = max(1, maxConcurrentDetails)
        self.maxAttempts = max(1, maxAttempts)
        self.firstDelay = firstDelay
    }

    func delay(afterAttempt attempt: Int) -> Duration {
        firstDelay * (1 << max(0, attempt - 1))
    }
}
