import Foundation

public struct SyncReport: Equatable, Sendable {
    public enum Result: Equatable, Sendable {
        case finished(items: Int)
        case skipped
        case failed(Hint)
    }

    public var connector: Connector.ID
    public var capability: Capability
    public var result: Result

    public init(connector: Connector.ID, capability: Capability, result: Result) {
        self.connector = connector
        self.capability = capability
        self.result = result
    }
}

public struct SyncJob: Equatable, Sendable {
    var connector: Connector.ID
    var capability: Capability
    var startedAt: Date

    init(connector: Connector.ID, capability: Capability, startedAt: Date) {
        self.connector = connector
        self.capability = capability
        self.startedAt = startedAt
    }
}

public struct RunProgress: Equatable, Sendable {
    public let done: Int
    public let total: Int

    public init?(done: Int, total: Int) {
        guard total > 0 else { return nil }
        self.total = total
        self.done = min(max(done, 0), total)
    }
}
