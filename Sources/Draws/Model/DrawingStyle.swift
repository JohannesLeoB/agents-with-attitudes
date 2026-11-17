import Foundation

public struct DrawingRange: Sendable, Equatable {
    public let low: Double
    public let high: Double
    public let step: Double

    public var bounds: ClosedRange<Double> { low...high }
}

public struct DrawingFront: Identifiable, Sendable, Equatable {
    public let id: String
    public let zone: Int
    public let cabinet: Int
    public let name: String
}

public struct DrawingStyle: Equatable, Sendable {
    public var azimuth: Double
    public var elevation: Double
    public var faces: [String]
    public var edge: Double
    public var outline: Double
    public var shadow: Bool
    public var strength: Double
    public var accent: String?
    public var accentColor: String?

    public static let azimuthRange = DrawingRange(low: 0, high: 355, step: 5)
    public static let elevationRange = DrawingRange(low: 0, high: 90, step: 5)
    public static let edgeRange = DrawingRange(low: 0, high: 1, step: 0.02)
    public static let outlineRange = DrawingRange(low: 0, high: 2, step: 0.05)
    public static let strengthRange = DrawingRange(low: 0, high: 60, step: 2)
    static let percent = 100.0

    public init(look: Look, iso: IsoStyle, faces: [String], accentColor: String?) {
        azimuth = look.azimuth
        elevation = look.tilt
        self.faces = faces
        edge = iso.edge
        outline = iso.outline
        shadow = iso.shadow > 0
        strength = iso.shadow * Self.percent
        accent = iso.accent
        self.accentColor = accentColor
    }

    public var view: ViewSpec { ViewSpec(kind: .iso, azimuth: azimuth, elevation: elevation) }

    public func iso(_ base: IsoStyle) -> IsoStyle {
        var style = base
        style.edge = edge
        style.outline = outline
        style.shadow = shadow ? strength / Self.percent : 0
        style.accent = accent
        style.faces = faces
        style.accentColor = accentColor
        return style
    }
}
