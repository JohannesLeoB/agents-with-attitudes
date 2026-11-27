import Foundation

public protocol RawFallback: RawRepresentable, Decodable where RawValue == String {
    static var fallback: Self { get }
}

extension RawFallback {
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .fallback
    }
}
