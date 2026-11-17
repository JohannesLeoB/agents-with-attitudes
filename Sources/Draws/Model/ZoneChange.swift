import Foundation

public struct ZoneChange: Hashable, Sendable {
    public var segments: Set<Int>
    public var removed: Int
    public var dropped: Bool

    public init(segments: Set<Int> = [], removed: Int = 0, dropped: Bool = false) {
        self.segments = segments
        self.removed = removed
        self.dropped = dropped
    }

    public var isEmpty: Bool { segments.isEmpty && removed == 0 && !dropped }

    public var count: Int { segments.count + removed }
}
