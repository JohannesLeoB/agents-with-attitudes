import Core
import Foundation

enum ListingEngine {
    static let rowLimit = 40
    static var timeZone: TimeZone { .current }

    static var locale: Locale { Format.locale(of: .main) }

    static func money(_ value: Double?) -> String? {
        guard let value else { return nil }
        guard let currency = Locale.current.currency?.identifier else { return Format.amount(value, digits: 2, locale: locale) }
        return value.formatted(.currency(code: currency).precision(.fractionLength(0...2)).locale(locale))
    }

    static func wholeNumber(_ value: Double) -> String {
        Format.amount(value, digits: 0, locale: locale)
    }

    static func format(_ date: Date, _ template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func day(_ date: Date) -> String { format(date, "ddMMyyyy") }

    static func shortDay(_ date: Date) -> String { format(date, "ddMMyy") }

    static func dateTime(_ date: Date) -> String { format(date, "EEEdMMMyyyyHHmm") }

    static func clip(_ rows: [Phrase], total: Int) -> [Phrase] {
        guard total > rows.count else { return rows }
        return rows + [.make("assistant.list.more", String(total - rows.count))]
    }

    static func hours(_ seconds: Int) -> String {
        String(format: "%.1f", Double(seconds) / 3600)
    }

    static func duration(_ seconds: Int) -> Phrase {
        if seconds >= 3600 { return .make("assistant.time.hours", hours(seconds)) }
        return .make("assistant.time.minutes", String(Int((Double(seconds) / 60).rounded())))
    }
}
