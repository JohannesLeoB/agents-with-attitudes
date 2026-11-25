public struct ColorValue: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

extension ColorValue {
    public var inverted: ColorValue { ColorValue(1 - red, 1 - green, 1 - blue, alpha) }

    public static func hex(_ text: String) -> ColorValue {
        let digits = text.hasPrefix("#") ? String(text.dropFirst()) : text
        let value = digits.count == 6 ? UInt32(digits, radix: 16) ?? 0 : 0
        return ColorValue(Double((value >> 16) & 0xff) / 255, Double((value >> 8) & 0xff) / 255, Double(value & 0xff) / 255, 1)
    }
}
