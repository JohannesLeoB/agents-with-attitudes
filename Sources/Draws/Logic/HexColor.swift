import CoreGraphics
import Foundation

public enum HexColor {
    static let byteScale = 255.0

    public static func parse(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return (Double((value >> 16) & 0xff) / byteScale, Double((value >> 8) & 0xff) / byteScale, Double(value & 0xff) / byteScale)
    }

    public static func format(red: Double, green: Double, blue: Double) -> String {
        func byte(_ value: Double) -> Int { Int((min(1, max(0, value)) * byteScale).rounded()) }
        return String(format: "#%02x%02x%02x", byte(red), byte(green), byte(blue))
    }

    static func scale(_ hex: String, _ factor: Double) -> String {
        guard let color = parse(hex) else { return hex }
        return format(red: color.red * factor, green: color.green * factor, blue: color.blue * factor)
    }

    static func mix(_ first: String, _ second: String, _ share: Double) -> String {
        guard let a = parse(first), let b = parse(second) else { return second }
        let t = min(1, max(0, share))
        return format(red: a.red * t + b.red * (1 - t), green: a.green * t + b.green * (1 - t), blue: a.blue * t + b.blue * (1 - t))
    }

    static func cg(_ hex: String) -> CGColor {
        let color = parse(hex) ?? (0, 0, 0)
        return CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)
    }
}
