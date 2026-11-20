import Foundation

public struct SyncReporter: Sendable {
    private let deliver: @Sendable (RunProgress) -> Void

    public init(_ deliver: @escaping @Sendable (RunProgress) -> Void) {
        self.deliver = deliver
    }

    public func callAsFunction(done: Int, total: Int) {
        guard let progress = RunProgress(done: done, total: total) else { return }
        deliver(progress)
    }
}

public struct SyncOutcome: Sendable {
    var deliveries: [DataKind: [any SyncRecord]]

    public init(deliveries: [DataKind: [any SyncRecord]] = [:]) {
        self.deliveries = deliveries
    }

    var count: Int { deliveries.values.reduce(0) { $0 + $1.count } }
}
