import Foundation

public enum DecimalText {
    public static func text(_ value: Double, locale: Locale) -> String {
        value.formatted(.number.locale(locale).grouping(.never))
    }

    public static func value(_ text: String, locale: Locale) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.isLenient = false
        if let number = formatter.number(from: clean) { return number.doubleValue }
        let point = Locale(identifier: "en_US_POSIX")
        formatter.locale = point
        return formatter.number(from: clean)?.doubleValue
    }
}
