import Foundation
import Synchronization

public final class CadenceClock<Key: Hashable & Sendable>: Sendable {
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    private struct State {
        var timers: [Key: Task<Void, Never>] = [:]
        var running: Set<Key> = []
    }

    private let state = Mutex(State())
    private let sleep: Sleep

    public init(sleep: @escaping Sleep = { try await Task.sleep(for: $0) }) {
        self.sleep = sleep
    }

    deinit {
        state.withLock { $0.timers.values.forEach { $0.cancel() } }
    }

    public func plan(_ key: Key, _ cadence: Cadence, tick: @escaping @Sendable () async -> Void) {
        var timer: Task<Void, Never>?
        if case .every(let interval) = cadence {
            let sleep = self.sleep
            timer = Task {
                while !Task.isCancelled {
                    do { try await sleep(interval) } catch { return }
                    guard !Task.isCancelled else { return }
                    await tick()
                }
            }
        }
        let previous = state.withLock { current -> Task<Void, Never>? in
            let old = current.timers[key]
            current.timers[key] = timer
            return old
        }
        previous?.cancel()
    }

    public func stop(_ key: Key) {
        let old = state.withLock { $0.timers.removeValue(forKey: key) }
        old?.cancel()
    }

    public func stopAll() {
        let old = state.withLock { current -> [Task<Void, Never>] in
            let all = Array(current.timers.values)
            current.timers = [:]
            return all
        }
        old.forEach { $0.cancel() }
    }

    public func begin(_ key: Key) -> Bool {
        state.withLock { $0.running.insert(key).inserted }
    }

    public func end(_ key: Key) {
        _ = state.withLock { $0.running.remove(key) }
    }
}
