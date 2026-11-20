import Foundation

public enum LockDelay: String, CaseIterable, Sendable {
    case immediately
    case minute1
    case minutes5
    case minutes15

    public var key: String { "settings.lock.delay." + rawValue }
}
