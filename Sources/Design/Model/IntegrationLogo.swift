public struct IntegrationLogo: Equatable, Sendable {
    public enum Kind: Sendable {
        case full
        case wide
        case mark
    }

    public let resource: String
    public let kind: Kind
    public let ground: KeyPath<Colors, ColorValue> & Sendable

    public init(resource: String, kind: Kind, ground: KeyPath<Colors, ColorValue> & Sendable = \.sheet) {
        self.resource = resource
        self.kind = kind
        self.ground = ground
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.resource == rhs.resource && lhs.kind == rhs.kind && lhs.ground == rhs.ground
    }
}
