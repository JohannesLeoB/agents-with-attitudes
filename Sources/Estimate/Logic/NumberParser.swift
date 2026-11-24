import Foundation

enum NumberParser {
    static func decimal(_ input: String) -> Decimal? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let withoutCurrency = trimmed
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "EUR", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized: String
        if withoutCurrency.contains(",") {
            normalized = withoutCurrency
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: ".")
        } else {
            normalized = withoutCurrency
        }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func double(_ input: String) -> Double? {
        guard let decimal = decimal(input) else { return nil }
        return decimal.double
    }
}
