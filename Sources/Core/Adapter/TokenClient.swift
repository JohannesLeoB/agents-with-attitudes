import Foundation
import Synchronization

public final class TokenClient<Token: TokenState>: AccessTokenPort, Sendable {
    static var expirySkew: TimeInterval { 60 }
    static var chainLimit: Int { 8 }

    private let state: Mutex<Token>
    private let refresher: any TokenRefreshPort
    private let clock: @Sendable () -> Date
    private let flight: RefreshFlight<Token>
    private let isRejection: @Sendable (any Error) -> Bool
    private let renewed: @Sendable (Token) -> Void
    private let failed: @Sendable (any Error) -> Void

    public init(state: Token, refresher: any TokenRefreshPort, clock: @escaping @Sendable () -> Date, flight: RefreshFlight<Token>,
                isRejection: @escaping @Sendable (any Error) -> Bool,
                renewed: @escaping @Sendable (Token) -> Void = { _ in }, failed: @escaping @Sendable (any Error) -> Void = { _ in }) {
        self.state = Mutex(state)
        self.refresher = refresher
        self.clock = clock
        self.flight = flight
        self.isRejection = isRejection
        self.renewed = renewed
        self.failed = failed
    }

    public func accessToken() async throws -> String {
        var current = state.withLock { $0 }
        if fresh(current) { return current.accessToken }
        current = newest(current)
        let settled = current
        state.withLock { $0 = settled }
        if fresh(current) { return current.accessToken }
        guard let refreshToken = current.refreshToken else {
            failed(SignInFailure.refreshUnavailable)
            throw SignInFailure.refreshUnavailable
        }
        let next = try await flight.run(refreshToken, reuse: { [self] in fresh($0) }) { [self] in
            try await refresh(settled, refreshToken)
        }
        state.withLock { $0 = next }
        return next.accessToken
    }

    private func newest(_ start: Token) -> Token {
        var current = start
        for _ in 0..<Self.chainLimit {
            guard let key = current.refreshToken, let next = flight.recent(key), next != current else { break }
            current = next
        }
        return current
    }

    private func fresh(_ token: Token) -> Bool {
        token.expiresAt.timeIntervalSince(clock()) > Self.expirySkew
    }

    private func refresh(_ current: Token, _ refreshToken: String) async throws -> Token {
        do {
            let token = try await refresher.refresh(refreshToken: refreshToken)
            let next = current.renewed(by: token, refreshToken: refreshToken, now: clock())
            renewed(next)
            return next
        } catch {
            if isRejection(error) { failed(error) }
            throw error
        }
    }
}
