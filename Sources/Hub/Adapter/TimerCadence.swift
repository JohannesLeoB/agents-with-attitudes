import Core
import Foundation
import Synchronization

public final class TimerCadence: CadencePort {
    private struct Pair: Hashable, Sendable {
        let connector: Connector.ID
        let capability: Capability
    }

    private let clock: CadenceClock<Pair>
    private let runner = Mutex<SyncPort?>(nil)

    public init(sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        clock = CadenceClock(sleep: sleep)
    }

    public func attach(_ runner: @escaping SyncPort) {
        self.runner.withLock { $0 = runner }
    }

    public func plan(_ connector: Connector.ID, _ capability: Capability, _ cadence: Cadence) {
        clock.plan(Pair(connector: connector, capability: capability), cadence) { [weak self] in
            _ = await self?.trigger(connector, capability)
        }
    }

    @discardableResult
    public func trigger(_ connector: Connector.ID, _ capability: Capability) async -> SyncReport {
        let pair = Pair(connector: connector, capability: capability)
        guard let runner = runner.withLock({ $0 }), clock.begin(pair) else {
            return SyncReport(connector: connector, capability: capability, result: .skipped)
        }
        let report = await runner(connector, capability)
        clock.end(pair)
        return report
    }
}

final class FolderChanges: FolderWatchPort {
    static let longestPause: Duration = .seconds(300)

    private let firstPause: Duration
    private let tasks = Mutex<[String: Task<Void, Never>]>([:])

    init(firstPause: Duration) {
        self.firstPause = firstPause
    }

    deinit {
        tasks.withLock { $0.values.forEach { $0.cancel() } }
    }

    func start(
        _ key: String,
        port: any ChangePort,
        isTransient: @escaping @Sendable (any Error) -> Bool,
        fire: @escaping @Sendable () async -> Void,
        unavailable: @escaping @Sendable () -> Void
    ) {
        let firstPause = self.firstPause
        let task = Task {
            var wait = firstPause
            while !Task.isCancelled {
                do {
                    for try await _ in port.changes() {
                        wait = firstPause
                        await fire()
                    }
                } catch {
                    if Task.isCancelled { return }
                    if !isTransient(error) {
                        unavailable()
                        return
                    }
                }
                do { try await Task.sleep(for: wait) } catch { return }
                wait = min(wait * 2, Self.longestPause)
            }
        }
        let previous = tasks.withLock { current -> Task<Void, Never>? in
            let old = current[key]
            current[key] = task
            return old
        }
        previous?.cancel()
    }

    func stop(_ key: String) {
        let old = tasks.withLock { $0.removeValue(forKey: key) }
        old?.cancel()
    }
}
