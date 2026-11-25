import Foundation

public struct SketchCorner: Hashable, Sendable {
    public let point: SketchPoint
    public let degrees: Double
    public let bisector: SketchPoint
    public let walls: [String]

    public static let tolerance = 0.5

    public var isSquare: Bool { abs(degrees - Double(QuarterTurn.degrees)) <= Self.tolerance }

    public var isStraight: Bool { degrees >= Double(QuarterTurn.degrees * 2) - Self.tolerance }
}
