import Chrome
import Core
import Foundation

enum RelativeDates {
    static func relative(_ date: Date, appearance: Appearance, now: Date = Date()) -> String {
        let span = DateInterval(start: min(date, now), end: max(date, now))
        if Calendar.current.dateComponents([.minute], from: span.start, to: span.end).minute == 0 {
            return appearance.string("settings.date.justNow")
        }
        if date > now { return day(date, appearance: appearance, now: now) }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = appearance.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func day(_ date: Date, appearance: Appearance, now: Date = Date()) -> String {
        Format.day(date, locale: appearance.locale, now: now)
    }
}
