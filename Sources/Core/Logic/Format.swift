import Foundation

public enum Format {
    public static func locale(of bundle: Bundle) -> Locale {
        guard let language = bundle.preferredLocalizations.first else { return .current }
        let chosen = Locale(identifier: language)
        return Locale.current.language.languageCode == chosen.language.languageCode ? .current : chosen
    }

    public static func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale(of: .main)))
    }

    public static func amount(_ value: Double, digits: Int, locale: Locale) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }

    public static func day(_ date: Date, locale: Locale, now: Date = Date(), time: Bool = false) -> String {
        let calendar = Calendar.current
        var style = Date.FormatStyle.dateTime.day().month(.abbreviated).locale(locale)
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) { style = style.year() }
        if time { style = style.hour().minute() }
        return date.formatted(style)
    }

    public static func bytes(_ count: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.zeroPadsFractionDigits = false
        return formatter.string(fromByteCount: Int64(count))
    }
}

public enum Initials {
    public static let codeLength = 3

    private static let particles: Set<String> = [
        "ii", "iii", "iv", "jr", "jr.", "sr", "sr.", "de", "la", "del", "y", "von", "van", "der", "den", "da", "di", "du"
    ]

    private static let titles: Set<String> = [
        "prof", "prof.", "dr", "dr.", "dr.-ing.", "dr.-ing", "dipl.-ing.", "dipl.-ing", "dipl.", "ing.", "mag.", "mag", "med.", "rer.", "nat.",
        "herr", "frau", "mr", "mr.", "mrs", "mrs.", "ms", "ms.", "mme", "mme."
    ]

    private static let companyForms: Set<String> = [
        "gmbh", "mbh", "ag", "kg", "co", "co.", "ohg", "gbr", "ug", "e.k.", "e.v.", "se", "ltd", "ltd.", "inc", "inc.", "llc", "plc", "sa", "s.a."
    ]

    private static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: true
        default: false
        }
    }

    private static func face(_ word: Substring) -> String {
        guard let letter = word.first(where: { $0.unicodeScalars.first.map(isLetter) ?? false }) else { return "" }
        return String(letter).uppercased()
    }

    private static func cased(_ letter: String) -> Bool {
        letter.lowercased() != letter.uppercased()
    }

    private static func cleaned(_ name: String) -> String {
        var text = name.replacingOccurrences(of: #"\([^)]*\)?|\[[^\]]*\]?"#, with: " ", options: .regularExpression)
        text = text.filter { !"\"'\u{201C}\u{201D}\u{201E}\u{00AB}\u{00BB}".contains($0) }
        let parts = text.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2, !parts[1].isEmpty, parts[0].split(separator: " ").count <= 2, !companyForms.contains(parts[1].lowercased()) {
            text = parts[1] + " " + parts[0]
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func from(_ name: String) -> String {
        var text = cleaned(name)
        if let range = text.range(of: #"^An\s+(?=\S+\s+\S)"#, options: .regularExpression) {
            text.removeSubrange(range)
        }
        let words = text.split(whereSeparator: \.isWhitespace).filter { word in
            let lower = word.lowercased()
            return word.unicodeScalars.contains(where: isLetter) && !particles.contains(lower) && !titles.contains(lower)
                && !companyForms.contains(lower) && !companyForms.contains(lower.trimmingCharacters(in: CharacterSet(charactersIn: ",.")))
        }
        guard let first = words.first, let last = words.last else { return "" }
        let lead = face(first)
        guard words.count > 1, cased(lead) else { return lead }
        return lead + face(last)
    }

    public static func avatar(code: String, name: String) -> String {
        let own = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return own.isEmpty ? from(name) : String(own.prefix(codeLength))
    }
}

public enum PlaceholderEngine {
    public static func fill(_ template: String, _ values: [String]) -> String {
        var result = ""
        var index = template.startIndex
        while index < template.endIndex {
            if template[index] == "{", let close = template[index...].firstIndex(of: "}"),
               let number = position(template[template.index(after: index)..<close]), values.indices.contains(number - 1) {
                result += values[number - 1]
                index = template.index(after: close)
            } else {
                result.append(template[index])
                index = template.index(after: index)
            }
        }
        return result
    }

    private static func position(_ digits: Substring) -> Int? {
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(digits)
    }
}

public enum AddressSplitParser {
    public struct Result: Equatable, Sendable {
        public let street: String
        public let houseNumber: String?
        let unclear: Bool

        init(street: String, houseNumber: String?, unclear: Bool = false) {
            self.street = street
            self.houseNumber = houseNumber
            self.unclear = unclear
        }
    }

    private static let extraTokens: Set<String> = [
        "stock", "og", "eg", "hinterhof", "hinterhaus", "vorderhaus", "vh", "hh", "etage",
        "aufgang", "eingang", "wareneingang", "bitte", "gebäude", "haus", "links", "rechts",
        "hof", "seitenflügel", "dachgeschoss", "keller", "zimmer", "büro", "planta", "apt",
        "unit", "of", "co", "app"
    ]

    static func hasExtra(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.contains("c/o") { return true }
        let tokens = lower.split(whereSeparator: {
            $0.isLetter == false && $0.isNumber == false && $0 != "-"
        })
        return tokens.contains { extraTokens.contains(String($0)) }
    }

    public static func parse(_ line: String) -> Result {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
        guard text.isEmpty == false else { return .init(street: "", houseNumber: nil) }

        guard text.rangeOfCharacter(from: .decimalDigits) != nil else {
            return .init(street: text, houseNumber: nil)
        }

        if hasExtra(text) {
            return .init(street: text, houseNumber: nil, unclear: true)
        }

        if text.contains(" - ") || text.contains(" – ") {
            return .init(street: text, houseNumber: nil, unclear: true)
        }

        let parts = text.split(separator: " ").map(String.init)

        if parts.filter({ isHouseNumber($0.replacingOccurrences(of: ",", with: "")) }).count > 1 {
            return .init(street: text, houseNumber: nil, unclear: true)
        }

        guard parts.count >= 2 else {
            return .init(street: text, houseNumber: nil, unclear: true)
        }

        if isHouseNumber(parts[0].replacingOccurrences(of: ",", with: "")) {
            let number = parts[0].replacingOccurrences(of: ",", with: "")
            let rest = parts.dropFirst().joined(separator: " ")
            guard rest.isEmpty == false else { return .init(street: text, houseNumber: nil, unclear: true) }
            return .init(street: rest, houseNumber: number)
        }

        let last = parts[parts.count - 1]
        guard isHouseNumber(last) else {
            return .init(street: text, houseNumber: nil, unclear: true)
        }
        let street = parts.dropLast().joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        guard street.isEmpty == false,
              street.rangeOfCharacter(from: .letters) != nil else {
            return .init(street: text, houseNumber: nil, unclear: true)
        }
        return .init(street: street, houseNumber: last)
    }

    static func isHouseNumber(_ token: String) -> Bool {
        let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
        guard let first = trimmed.first, first.isNumber, first.isASCII else { return false }
        if trimmed.count >= 5, trimmed.allSatisfy({ $0.isNumber }) { return false }
        let allowed = CharacterSet(charactersIn: "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-/")
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }

        var letterRun = 0
        for character in trimmed {
            if character.isLetter {
                letterRun += 1
                if letterRun > 3 { return false }
            } else {
                letterRun = 0
            }
        }
        return true
    }
}
