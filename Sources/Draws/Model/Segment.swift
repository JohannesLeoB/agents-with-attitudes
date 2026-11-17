import Foundation

public enum SegmentKind: String, Codable, Hashable, Sendable, CaseIterable {
    case plain
    case door
    case sink
    case dishwasher
    case drawers

    public var key: String { "draws.kind." + rawValue }
}

public struct Segment: Codable, Hashable, Sendable {
    public var width: Int
    public var kind: SegmentKind
    public var count: Int
    public var code: String

    public init(width: Int, kind: SegmentKind = .plain, count: Int = 0, code: String = "") {
        self.width = width
        self.kind = kind
        self.count = count
        self.code = code
    }
}
