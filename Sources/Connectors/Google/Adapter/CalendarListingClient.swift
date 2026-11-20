import Assistant
import Core
import Foundation
import Hub
import Mail

struct CalendarListingClient: CalendarPort {
    let calendar: any CalendarFetchPort

    var hasTeamCalendars: Bool { true }

    func calendars() async throws -> [CalendarRef] {
        do {
            return try await calendar.listCalendars().map { CalendarRef(id: $0.id, title: $0.title) }
        } catch {
            throw GoogleFailureEngine.port(error)
        }
    }

    func events(calendarID: String?, query: String?, withinDays: Int) async throws -> [CalendarEntry] {
        do {
            return try await calendar.upcomingEvents(calendarID: calendarID, query: query, withinDays: withinDays)
                .map { CalendarEntry(id: $0.id, title: $0.title, startsAt: $0.startsAt, isAllDay: $0.isAllDay,
                                     location: $0.location) }
        } catch {
            throw GoogleFailureEngine.port(error)
        }
    }
}
