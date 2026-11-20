import Core
import Foundation
import Observation

@MainActor @Observable
public final class RecordFeedState<T: SyncRecord>: RecordFeedPort {
    public private(set) var items: [T] = []
    public private(set) var phase: FeedPhase = .empty

    @ObservationIgnored private var refresher: (@MainActor () async -> Void)?
    @ObservationIgnored private var before: FeedPhase?

    public init(refresher: @escaping @MainActor () async -> Void) {
        self.refresher = refresher
    }

    public func refresh() async {
        await refresher?()
    }

    func begin() {
        before = phase
        phase = .loading
    }

    func end() {
        if phase == .loading, let before { phase = before }
        before = nil
    }

    public func apply(connector: Connector.ID, records: [any SyncRecord], at: Date) {
        items = items.filter { $0.connector != connector } + records.compactMap { $0 as? T }
        phase = .current(since: at)
    }

    func drop(connector: Connector.ID) {
        items = items.filter { $0.connector != connector }
        if items.isEmpty, case .current = phase { phase = .empty }
    }

    func disturb(_ hint: Hint) {
        phase = .disturbed(hint)
    }
}
