import Foundation

public struct EstimateNote: Codable, Equatable, Sendable {
    public let key: String
    public let arguments: [String]

    public init(_ key: String, _ arguments: [String] = []) {
        self.key = key
        self.arguments = arguments
    }

    private enum CodingKeys: String, CodingKey {
        case key, arguments
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let stored = Self.currentKey(try container.decode(String.self, forKey: .key))
        let arguments = try container.decode([String].self, forKey: .arguments).map(Self.currentKey)
        if stored.hasPrefix(Self.excludedHint + ".") {
            key = Self.excludedHint
            self.arguments = ["estimate.exclude." + stored.dropFirst(Self.excludedHint.count + 1)]
        } else {
            key = stored
            self.arguments = arguments
        }
    }

    static let storedWord = "calc"
    static let excludedHint = "estimate.hint.excluded"
    public static let openFieldsHint = "estimate.hint.openFields"
    static let currentWord = "estimate"
    static let renamedWords = [("carcass", "cabinet"), ("Carcass", "Cabinet")]

    static func currentKey(_ stored: String) -> String {
        let key = stored.hasPrefix(storedWord + ".") ? currentWord + stored.dropFirst(storedWord.count) : stored
        guard key.hasPrefix(currentWord + ".") else { return key }
        return renamedWords.reduce(key) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    public init?(json: String) {
        guard let notice = try? JSONDecoder().decode(EstimateNote.self, from: Data(json.utf8)) else { return nil }
        self = notice
    }

    var json: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static func amount(_ value: Decimal) -> String {
        let handler = NSDecimalNumberHandler(
            roundingMode: .bankers, scale: 0, raiseOnExactness: false,
            raiseOnOverflow: false, raiseOnUnderflow: false, raiseOnDivideByZero: false)
        return NSDecimalNumber(decimal: value).rounding(accordingToBehavior: handler).stringValue
    }

    static func fixed(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }

    static func measure(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}
