import Foundation

public struct SyncOutcome: Sendable {
    var deliveries: [DataKind: [any SyncRecord]]

    public init(deliveries: [DataKind: [any SyncRecord]] = [:]) {
        self.deliveries = deliveries
    }

    var count: Int { deliveries.values.reduce(0) { $0 + $1.count } }
}
