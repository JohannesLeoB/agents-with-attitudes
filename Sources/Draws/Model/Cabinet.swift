import Foundation

public enum CabinetKind: String, Codable, CaseIterable, Sendable {
    case base, wall, tall, top, cornerBase, cornerWall, open, housing
}

public struct Cabinet: Hashable, Sendable {
    public var kind: CabinetKind
    public var width: Double?
    public var height: Double?
    public var depth: Double?
    public var fronts: [Front]?
    public var name: String?
    public var features: Features?
    public var materials: Materials?

    public init(kind: CabinetKind, width: Double? = nil, height: Double? = nil, depth: Double? = nil, fronts: [Front]? = nil,
                name: String? = nil,
                features: Features? = nil, materials: Materials? = nil) {
        self.kind = kind; self.width = width; self.height = height; self.depth = depth; self.fronts = fronts
        self.name = name
        self.features = features; self.materials = materials
    }
}
