import Foundation

public struct DrawsSegmentInfo: Sendable {
    public let width: Int
    public let code: String
    public let type: String
    public let height: Int?
    public let depth: Int?
    public let split: String
    public let hinge: String
    public let fronts: [String]

    public init(width: Int, code: String, type: String = "", height: Int? = nil, depth: Int? = nil, split: String = "", hinge: String = "",
                fronts: [String] = []) {
        self.width = width
        self.code = code
        self.type = type
        self.height = height
        self.depth = depth
        self.split = split
        self.hinge = hinge
        self.fronts = fronts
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

public struct DrawsTypeInfo: Sendable {
    public let type: String
    public let name: String
    public let size: String

    public init(type: String, name: String, size: String) {
        self.type = type
        self.name = name
        self.size = size
    }
}

public struct DrawsMaterialInfo: Sendable {
    public static let none = "none"
    public static let followFront = "front"
    public static let plinth = "plinth"

    public let part: String
    public let option: String

    public init(part: String, option: String) {
        self.part = part
        self.option = option
    }
}

public struct DrawsOptionInfo: Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct DrawsSettingInfo: Sendable {
    public let path: String
    public let value: String
    public let status: String
    public let source: String

    public init(path: String, value: String, status: String, source: String) {
        self.path = path
        self.value = value
        self.status = status
        self.source = source
    }
}

public struct DrawsView: Sendable {
    public let zone: String
    public let zones: [String]
    public let shorthand: String
    public let segments: [DrawsSegmentInfo]
    public let selected: Int
    public let library: [DrawsCabinetInfo]
    public let types: [DrawsTypeInfo]
    public let splits: [String]
    public let materials: [DrawsMaterialInfo]
    public let options: [DrawsOptionInfo]
    public let heights: String
    public let unsettled: [DrawsSettingInfo]

    public init(zone: String, zones: [String], shorthand: String, segments: [DrawsSegmentInfo], selected: Int, library: [DrawsCabinetInfo],
                types: [DrawsTypeInfo] = [], splits: [String] = [], materials: [DrawsMaterialInfo] = [], options: [DrawsOptionInfo] = [],
                heights: String = "", unsettled: [DrawsSettingInfo] = []) {
        self.zone = zone
        self.zones = zones
        self.shorthand = shorthand
        self.segments = segments
        self.selected = selected
        self.library = library
        self.types = types
        self.splits = splits
        self.materials = materials
        self.options = options
        self.heights = heights
        self.unsettled = unsettled
    }

    public var total: Int { segments.reduce(0) { $0 + $1.width } }
}

public struct DrawsCabinetChange: Sendable {
    public var type: String?
    public var split: String?
    public var hinge: String?
    public var height: Int?
    public var depth: Int?

    public init(type: String? = nil, split: String? = nil, hinge: String? = nil, height: Int? = nil, depth: Int? = nil) {
        self.type = type
        self.split = split
        self.hinge = hinge
        self.height = height
        self.depth = depth
    }

    public var isEmpty: Bool { type == nil && split == nil && hinge == nil && height == nil && depth == nil }
}

public enum DrawsEdit: Sendable {
    case shorthand(String)
    case place(code: String, width: Int?, at: Int)
    case width(index: Int, width: Int)
    case move(from: Int, to: Int)
    case duplicate(Int)
    case remove(Int)
    case zone(Int)
    case addZone
    case cabinet(index: Int, change: DrawsCabinetChange)
    case reset(Int)
    case material(part: String, option: String)
}

public struct DrawsLayoutInfo: Sendable {
    public let id: String
    public let views: [String]

    public init(id: String, views: [String]) {
        self.id = id
        self.views = views
    }
}

public struct DrawsFrontInfo: Sendable {
    public let id: String
    public let zone: String
    public let cabinet: Int
    public let name: String

    public init(id: String, zone: String, cabinet: Int, name: String) {
        self.id = id
        self.zone = zone
        self.cabinet = cabinet
        self.name = name
    }
}

public enum DrawsDefect: Sendable {
    case pack(String)
    case noSheet
    case empty
    case failed(zone: String, reason: String)
    case misfit(zone: String, view: String)
    case drawing(zone: String, note: String)
    case overlap(zone: String, parts: [String])
    case cycle(zone: String, parts: [String])
}

public struct DrawsPlanView: Sendable {
    public let variant: String
    public let stage: String
    public let stages: [String]
    public let sheet: String
    public let format: String
    public let size: String
    public let scale: String
    public let layout: String
    public let layouts: [DrawsLayoutInfo]
    public let comparing: Bool
    public let azimuth: Int
    public let elevation: Int
    public let accent: String
    public let fronts: [DrawsFrontInfo]
    public let defects: [DrawsDefect]

    public init(variant: String, stage: String, stages: [String], sheet: String, format: String, size: String, scale: String, layout: String,
                layouts: [DrawsLayoutInfo], comparing: Bool, azimuth: Int, elevation: Int, accent: String, fronts: [DrawsFrontInfo],
                defects: [DrawsDefect]) {
        self.variant = variant
        self.stage = stage
        self.stages = stages
        self.sheet = sheet
        self.format = format
        self.size = size
        self.scale = scale
        self.layout = layout
        self.layouts = layouts
        self.comparing = comparing
        self.azimuth = azimuth
        self.elevation = elevation
        self.accent = accent
        self.fronts = fronts
        self.defects = defects
    }
}

public struct DrawsPlanChange: Sendable {
    public var layout: String?
    public var azimuth: Double?
    public var elevation: Double?
    public var accent: String?
    public var stage: String?

    public init(layout: String? = nil, azimuth: Double? = nil, elevation: Double? = nil, accent: String? = nil, stage: String? = nil) {
        self.layout = layout
        self.azimuth = azimuth
        self.elevation = elevation
        self.accent = accent
        self.stage = stage
    }
}

public protocol DrawsPort: Sendable {
    func view() async -> DrawsView?
    func apply(_ edit: DrawsEdit) async -> DrawsView?
    func plan() async -> DrawsPlanView?
    func change(_ plan: DrawsPlanChange) async -> DrawsPlanView?
}
