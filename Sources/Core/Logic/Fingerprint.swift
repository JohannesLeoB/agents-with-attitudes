import CryptoKit
import Foundation

public enum Fingerprint {
    public static let length = 16

    public static func of(_ data: Data) -> String {
        String(hex(data).prefix(length))
    }

    public static func hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public static func of(_ parts: [String]) -> String {
        of(Data(parts.joined(separator: "\n").utf8))
    }
}
