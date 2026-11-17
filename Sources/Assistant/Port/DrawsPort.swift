import Foundation

public struct DrawsSegmentInfo: Sendable {
    public let width: Int
    public let code: String
    public let type: String
    public let height: Int?
    public let depth: Int?
    public let division: String
    public let hinge: String

    public init(width: Int, code: String, type: String = "", height: Int? = nil, depth: Int? = nil, division: String = "", hinge: String = "") {
        self.width = width
        self.code = code
        self.type = type
        self.height = height
        self.depth = depth
        self.division = division
        self.hinge = hinge
    }
}

public struct DrawsCabinetInfo: Sendable {
    public let name: String
    public let code: String
    public let kind: String
    public let width: Int?
    public let size: String
    public let library: String

    public init(name: String, code: String, kind: String, width: Int?, size: String, library: String) {
        self.name = name
        self.code = code
        self.kind = kind
        self.width = width
        self.size = size
        self.library = library
    }
}

public struct DrawsView: Sendable {
    public let zone: String
    public let zones: [String]
    public let shorthand: String
    public let segments: [DrawsSegmentInfo]
    public let selected: Int
    public let library: [DrawsCabinetInfo]
    public let types: [String: String]
    public let divisions: [String]

    public init(zone: String, zones: [String], shorthand: String, segments: [DrawsSegmentInfo], selected: Int, library: [DrawsCabinetInfo],
                types: [String: String] = [:], divisions: [String] = []) {
        self.zone = zone
        self.zones = zones
        self.shorthand = shorthand
        self.segments = segments
        self.selected = selected
        self.library = library
        self.types = types
        self.divisions = divisions
    }

    public var total: Int { segments.reduce(0) { $0 + $1.width } }
}

public enum DrawsEdit: Sendable {
    case shorthand(String)
    case insert(width: Int, code: String, at: Int)
    case width(index: Int, width: Int)
    case move(from: Int, to: Int)
    case duplicate(Int)
    case remove(Int)
    case zone(Int)
    case addZone
    case type(index: Int, type: String)
    case division(index: Int, division: String)
    case hinge(index: Int, side: String)
    case height(index: Int, height: Int?)
    case depth(index: Int, depth: Int?)
    case reset(Int)
}

public protocol DrawsPort: Sendable {
    func view() async -> DrawsView?
    func apply(_ edit: DrawsEdit) async -> DrawsView?
}
