import Design

public enum OverviewSize: Equatable, Sendable, CaseIterable {
    case small
    case medium
    case large

    public var tileHeight: Double {
        switch self {
        case .small: Tokens.Size.overviewTileHeightSmall
        case .medium: Tokens.Size.overviewTileHeightMedium
        case .large: Tokens.Size.overviewTileHeightLarge
        }
    }

    public var fitsContent: Bool { self == .small }

    public var tileMinWidth: Double {
        switch self {
        case .small: Tokens.Size.overviewTileMinWidthSmall
        case .medium: Tokens.Size.overviewTileMinWidthMedium
        case .large: Tokens.Size.overviewTileMinWidthLarge
        }
    }

    public var lines: Int {
        switch self {
        case .small: Tokens.Count.overviewLinesSmall
        case .medium: Tokens.Count.overviewLinesMedium
        case .large: Tokens.Count.overviewLinesLarge
        }
    }
}
