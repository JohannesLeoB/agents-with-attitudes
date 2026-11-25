import Foundation

public enum Initials {
    public static let codeLength = 3

    /// Measures give no initial: a word starting with a digit (19mm), or a short word right after a number (26 mm, 4 Stk).
    private static let unitLength = 3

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
        let all = text.split(whereSeparator: \.isWhitespace)
        let units = Set(all.indices.dropFirst().filter { all[$0].count <= unitLength && all[$0 - 1].first?.isNumber == true })
        let words = all.indices.filter { !units.contains($0) && all[$0].first?.isNumber != true }.map { all[$0] }.filter { word in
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
