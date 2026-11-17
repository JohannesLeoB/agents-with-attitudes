import Foundation

public enum PackRuleParser {
    public enum Token: Equatable {
        case word(String)
        case text(String)
        case number(Double)
        case symbol(String)
    }

    public static let functions = ["beginnt", "enthält"]
    public static let reserved: Set<String> = ["and", "or", "nicht_in"]

    public static func parse(_ source: String) -> PackRule? {
        guard let tokens = tokens(source), !tokens.isEmpty else { return nil }
        var reader = Reader(tokens: tokens)
        guard let rule = reader.either(), reader.done else { return nil }
        return rule
    }

    public static func tokens(_ source: String) -> [Token]? {
        let characters = Array(source)
        var found: [Token] = []
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character.isWhitespace {
                index += 1
            } else if character == "\"" {
                var text = ""
                index += 1
                var closed = false
                while index < characters.count {
                    if characters[index] == "\\", index + 1 < characters.count {
                        text.append(characters[index + 1])
                        index += 2
                        continue
                    }
                    if characters[index] == "\"" {
                        closed = true
                        index += 1
                        break
                    }
                    text.append(characters[index])
                    index += 1
                }
                guard closed else { return nil }
                found.append(.text(text))
            } else if character.isNumber || (character == "-" && index + 1 < characters.count && characters[index + 1].isNumber) {
                var digits = String(character)
                index += 1
                while index < characters.count, characters[index].isNumber || characters[index] == "." {
                    digits.append(characters[index])
                    index += 1
                }
                guard let value = Double(digits), value.isFinite else { return nil }
                found.append(.number(value))
            } else if character.isLetter || character == "_" {
                var word = ""
                while index < characters.count, characters[index].isLetter || characters[index].isNumber || characters[index] == "_" {
                    word.append(characters[index])
                    index += 1
                }
                found.append(.word(word))
            } else {
                let pair = index + 1 < characters.count ? String([character, characters[index + 1]]) : ""
                if ["==", "!=", "<=", ">="].contains(pair) {
                    found.append(.symbol(pair))
                    index += 2
                } else if "()[],<>".contains(character) {
                    found.append(.symbol(String(character)))
                    index += 1
                } else {
                    return nil
                }
            }
        }
        return found
    }

    public struct Reader {
        public let tokens: [Token]
        public var index = 0

        public var done: Bool { index == tokens.count }

        public var next: Token? { index < tokens.count ? tokens[index] : nil }

        public mutating func take(_ token: Token) -> Bool {
            guard next == token else { return false }
            index += 1
            return true
        }

        public mutating func either() -> PackRule? {
            guard var rule = both() else { return nil }
            while take(.word("or")) {
                guard let right = both() else { return nil }
                rule = .or(rule, right)
            }
            return rule
        }

        public mutating func both() -> PackRule? {
            guard var rule = single() else { return nil }
            while take(.word("and")) {
                guard let right = single() else { return nil }
                rule = .and(rule, right)
            }
            return rule
        }

        public mutating func single() -> PackRule? {
            if take(.symbol("(")) {
                guard let inner = either(), take(.symbol(")")) else { return nil }
                return inner
            }
            if case .word(let name) = next, index + 1 < tokens.count, tokens[index + 1] == .symbol("(") {
                guard PackRuleParser.functions.contains(name) else { return nil }
                index += 2
                guard let subject = term(), take(.symbol(",")), let value = term(), take(.symbol(")")) else { return nil }
                return name == "beginnt" ? .begins(subject, value) : .contains(subject, value)
            }
            guard let left = term() else { return nil }
            if take(.word("nicht_in")) {
                guard take(.symbol("[")) else { return nil }
                var values: [PackTerm] = []
                if take(.symbol("]")) { return .notIn(left, values) }
                repeat {
                    guard let value = term(), value.isLiteral else { return nil }
                    values.append(value)
                } while take(.symbol(","))
                guard take(.symbol("]")) else { return nil }
                return .notIn(left, values)
            }
            guard case .symbol(let symbol) = next, let comparison = PackComparison(rawValue: symbol) else { return nil }
            index += 1
            guard let right = term() else { return nil }
            return .compare(left, comparison, right)
        }

        public mutating func term() -> PackTerm? {
            guard let token = next else { return nil }
            switch token {
            case .word(let name) where !PackRuleParser.reserved.contains(name):
                index += 1
                return .field(name)
            case .text(let text):
                index += 1
                return .text(text)
            case .number(let value):
                index += 1
                return .number(value)
            default:
                return nil
            }
        }
    }
}

extension PackTerm {
    public var isLiteral: Bool {
        if case .field = self { return false }
        return true
    }
}
