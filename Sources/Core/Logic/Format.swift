import Foundation

public enum Format {
    public static func locale(of bundle: Bundle) -> Locale {
        guard let language = bundle.preferredLocalizations.first else { return .current }
        let chosen = Locale(identifier: language)
        return Locale.current.language.languageCode == chosen.language.languageCode ? .current : chosen
    }

    public static func join(_ parts: [String], separator: String = " · ") -> String {
        parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: separator)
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

    public static func isoDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    public static func isoString(_ date: Date, fractional: Bool = false) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fractional ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return formatter.string(from: date)
    }

    /// A plain decimal in the user's language, without grouping, so it reads back as typed.
    public static func decimal(_ value: Double?) -> String {
        value.map { $0.formatted(.number.grouping(.never).locale(locale(of: .main))) } ?? ""
    }

    /// A measured value with its unit symbol in the user's language.
    public static func measure(_ value: Double, _ unit: Dimension) -> String {
        Measurement(value: value, unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.grouping(.never)).locale(locale(of: .main)))
    }

    public static func bytes(_ count: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.zeroPadsFractionDigits = false
        return formatter.string(fromByteCount: Int64(count))
    }
}
