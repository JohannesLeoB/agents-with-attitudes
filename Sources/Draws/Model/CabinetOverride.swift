import Foundation

public struct CabinetOverride: Codable, Hashable, Sendable {
    public var kind: CabinetKind?
    public var height: Int?
    public var depth: Int?
    public var split: String?
    public var hinge: HingeSide?

    public init(kind: CabinetKind? = nil, height: Int? = nil, depth: Int? = nil, split: String? = nil, hinge: HingeSide? = nil) {
        self.kind = kind
        self.height = height
        self.depth = depth
        self.split = split
        self.hinge = hinge
    }

    public var isEmpty: Bool { self == CabinetOverride() }

    public var division: Split? { split.flatMap(Split.init(name:)) }
}
