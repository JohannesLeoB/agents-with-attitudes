import Foundation

public actor RequestPace {
    public static let shared = RequestPace()

    static let baseSpacing: TimeInterval = 0.22
    static let tokenSpacing: TimeInterval = 0.02
    static let lockout: TimeInterval = 30
    static let retries = 2

    private let sleep: @Sendable (TimeInterval) async throws -> Void
    private let now: @Sendable () -> Date
    private var baseFree: [String: Date] = [:]
    private var tokenFree: [String: Date] = [:]
    private var locked: [String: Date] = [:]

    public init(
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.sleep = sleep
        self.now = now
    }

    public func run(base: String, token: String,
                    call: @Sendable () async throws -> (Data, URLResponse)) async throws -> (Data, URLResponse) {
        var attempt = 0
        while true {
            try await wait(base: base, token: token)
            let (data, response) = try await call()
            guard let reply = response as? HTTPURLResponse, reply.statusCode == 429 else { return (data, response) }
            let seconds = Self.retryAfter(reply) ?? Self.lockout
            locked[base] = now().addingTimeInterval(seconds)
            if attempt >= Self.retries { throw TableFailure.rateLimited(seconds: Int(seconds.rounded(.up))) }
            attempt += 1
        }
    }

    private func wait(base: String, token: String) async throws {
        let current = now()
        let start = [current, baseFree[base], tokenFree[token], locked[base]].compactMap { $0 }.max() ?? current
        baseFree[base] = start.addingTimeInterval(Self.baseSpacing)
        tokenFree[token] = start.addingTimeInterval(Self.tokenSpacing)
        let delay = start.timeIntervalSince(current)
        if delay > 0 { try await sleep(delay) }
    }

    private static func retryAfter(_ reply: HTTPURLResponse) -> TimeInterval? {
        guard let text = reply.value(forHTTPHeaderField: "Retry-After"), let seconds = TimeInterval(text), seconds > 0 else { return nil }
        return seconds
    }
}
