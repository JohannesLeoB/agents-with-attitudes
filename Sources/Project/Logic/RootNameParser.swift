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
        case serial(width: Int)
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
                if part == .serial, let mark = part.rawValue.first {
                    let width = rest.prefix { $0 == mark }.count
                    pieces.append(.serial(width: width))
                    rest = rest.dropFirst(width)
                } else {
                    pieces.append(.part(part))
                    rest = rest.dropFirst(part.rawValue.count)
                }
            } else {
                literal.append(rest.removeFirst())
            }
        }
        if !literal.isEmpty { pieces.append(.literal(literal)) }
        return pieces
    }

    public static func numbered(_ pattern: String) -> Bool {
        let parts = pieces(pattern)
        return parts.contains(.part(.year)) && parts.contains { if case .serial = $0 { true } else { false } }
    }

    static let leadingNumber = "^(\\d{4})[\\s_.-]+(\\d+)"

    public static func read(_ name: String, pattern: String) -> RootName? {
        let parsed = parse(name, pattern: pattern)
        if parsed?.year != nil, parsed?.serial != nil { return parsed }
        guard let regex = try? NSRegularExpression(pattern: leadingNumber),
              let match = regex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
              let yearRange = Range(match.range(at: 1), in: name), let serialRange = Range(match.range(at: 2), in: name)
        else { return parsed }
        return RootName(year: Int(name[yearRange]), serial: Int(name[serialRange]),
                        customer: parsed?.customer ?? "", code: parsed?.code ?? "")
    }

    public static func parse(_ name: String, pattern: String) -> RootName? {
        let parts = pieces(pattern)
        guard parts.contains(where: { if case .literal = $0 { false } else { true } }) else { return nil }
        var expression = "^"
        var order: [RootNamePart] = []
        for piece in parts {
            switch piece {
            case .literal(let text): expression += NSRegularExpression.escapedPattern(for: text)
            case .serial:
                order.append(.serial)
                expression += "(\\d+)"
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
            case .part(.serial): number(serial, width: RootNamePart.serial.rawValue.count)
            case .serial(let width): number(serial, width: width)
            case .part(.customer): clean(customer)
            case .part(.code): clean(code)
            }
        }
        .joined()
    }

    public static func id(year: Int, serial: Int) -> String {
        String(year) + "-" + number(serial, width: RootNamePart.serial.rawValue.count)
    }

    static func number(_ serial: Int, width: Int) -> String {
        let digits = String(serial)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    static func clean(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: unsafe).joined(separator: "-")
    }
}
