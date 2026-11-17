import Foundation

public struct CabinetOverride: Codable, Hashable, Sendable {
    public var kind: CabinetKind?
    public var height: Int?
    public var depth: Int?
    public var split: Split?
    public var hinge: HingeSide?

    public init(kind: CabinetKind? = nil, height: Int? = nil, depth: Int? = nil, split: Split? = nil, hinge: HingeSide? = nil) {
        self.kind = kind
        self.height = height
        self.depth = depth
        self.split = split
        self.hinge = hinge
    }

    enum CodingKeys: String, CodingKey {
        case kind, height, depth, split, hinge
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        kind = try values.decodeIfPresent(CabinetKind.self, forKey: .kind)
        height = try values.decodeIfPresent(Int.self, forKey: .height)
        depth = try values.decodeIfPresent(Int.self, forKey: .depth)
        split = try values.decodeIfPresent(String.self, forKey: .split).flatMap(Split.init(name:))
        hinge = try values.decodeIfPresent(HingeSide.self, forKey: .hinge)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encodeIfPresent(kind, forKey: .kind)
        try values.encodeIfPresent(height, forKey: .height)
        try values.encodeIfPresent(depth, forKey: .depth)
        try values.encodeIfPresent(split?.name, forKey: .split)
        try values.encodeIfPresent(hinge, forKey: .hinge)
    }

    public var isEmpty: Bool { self == CabinetOverride() }
}
