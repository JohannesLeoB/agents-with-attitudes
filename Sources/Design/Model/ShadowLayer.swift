public struct ShadowLayer: Sendable, Equatable {
    public let inset: Bool
    public let x: Double
    public let y: Double
    public let blur: Double
    public let spread: Double
    public let color: ColorValue

    public var isContour: Bool { !inset && blur == 0 && spread != 0 }

    public var reach: Double { inset ? 0 : blur + max(abs(x), abs(y)) + max(0, spread) }

    public static func reach(_ layers: [ShadowLayer]) -> Double { layers.map(\.reach).max() ?? 0 }
}
