import Foundation

public enum RootNamePart: String, CaseIterable, Sendable {
    case code = "STR-Nr"
    case customer = "Kunde"
    case year = "JJJJ"
    case serial = "NNN"
}

public struct RootName: Equatable, Sendable {
    public let year: Int?
    public let serial: Int?
    public let customer: String
    public let code: String
}

public enum RootNameParser {
    enum Piece: Equatable {
        case literal(String)
        case part(RootNamePart)
    }

    static let fence = CharacterSet(charactersIn: "<>").union(.whitespacesAndNewlines)
    static let unsafe = CharacterSet(charactersIn: "/:")

    static func pieces(_ pattern: String) -> [Piece] {
        var rest = Substring(pattern.trimmingCharacters(in: fence))
        var pieces: [Piece] = []
        var literal = ""
        while !rest.isEmpty {
            if let part = RootNamePart.allCases.first(where: { rest.hasPrefix($0.rawValue) }) {
                if !literal.isEmpty { pieces.append(.literal(literal)) }
                literal = ""
                pieces.append(.part(part))
                rest = rest.dropFirst(part.rawValue.count)
            } else {
                literal.append(rest.removeFirst())
            }
        }
        if !literal.isEmpty { pieces.append(.literal(literal)) }
        return pieces
    }

    public static func numbered(_ pattern: String) -> Bool {
        let parts = pieces(pattern)
        return parts.contains(.part(.year)) && parts.contains(.part(.serial))
    }

    public static func parse(_ name: String, pattern: String) -> RootName? {
        let parts = pieces(pattern)
        guard parts.contains(where: { if case .part = $0 { true } else { false } }) else { return nil }
        var expression = "^"
        var order: [RootNamePart] = []
        for piece in parts {
            switch piece {
            case .literal(let text): expression += NSRegularExpression.escapedPattern(for: text)
            case .part(let part):
                order.append(part)
                switch part {
                case .year: expression += "(\\d{4})"
                case .serial: expression += "(\\d+)"
                case .customer, .code: expression += "(.*?)"
                }
            }
        }
        expression += "$"
        guard let regex = try? NSRegularExpression(pattern: expression),
              let match = regex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) else { return nil }
        var values: [RootNamePart: String] = [:]
        for (index, part) in order.enumerated() {
            guard let range = Range(match.range(at: index + 1), in: name) else { continue }
            values[part] = String(name[range])
        }
        return RootName(year: values[.year].flatMap(Int.init), serial: values[.serial].flatMap(Int.init),
                        customer: values[.customer] ?? "", code: values[.code] ?? "")
    }

    public static func name(_ pattern: String, year: Int, serial: Int, customer: String, code: String) -> String {
        pieces(pattern).map { piece in
            switch piece {
            case .literal(let text): text
            case .part(.year): String(year)
            case .part(.serial): number(serial)
            case .part(.customer): clean(customer)
            case .part(.code): clean(code)
            }
        }
        .joined()
    }

    public static func id(year: Int, serial: Int) -> String {
        String(year) + "-" + number(serial)
    }

    static func number(_ serial: Int) -> String {
        let digits = String(serial)
        let width = RootNamePart.serial.rawValue.count
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    static func clean(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: unsafe).joined(separator: "-")
    }
}
