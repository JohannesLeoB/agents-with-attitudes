public struct ConnectorLogo: Equatable, Sendable {
    public enum Kind: Sendable {
        case full
        case wide
        case mark
    }

    public let resource: String
    public let kind: Kind
    /// The brand's own ground behind the logo, as the connector brings it; nil lays the logo on paper.
    public let ground: ColorValue?

    public init(resource: String, kind: Kind, ground: ColorValue? = nil) {
        self.resource = resource
        self.kind = kind
        self.ground = ground
    }
}
