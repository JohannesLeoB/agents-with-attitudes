import Foundation

struct CalendarEvent: Identifiable, Equatable, Sendable {
    var id: String
    var title: String
    var startsAt: Date?
    var endsAt: Date?
    var isAllDay: Bool
    var location: String?
    var calendarID: String
    var link: URL? = nil
}
