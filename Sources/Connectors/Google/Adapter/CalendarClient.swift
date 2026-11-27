import Assistant
import Core
import Foundation
import PDFKit

struct CalendarClient: CalendarFetchPort {
    static let root = "https://www.googleapis.com/calendar/v3"
    static let primary = "primary"
    static let upcomingLimit = "20"
    static let calendarListLimit = "250"
    static let secondsPerDay: TimeInterval = 86_400

    let requests: RequestClient
    let clock: @Sendable () -> Date

    init(requests: RequestClient, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.requests = requests
        self.clock = clock
    }

    func listCalendars() async throws -> [EventCalendar] {
        let url = try RequestClient.url(Self.root + "/users/me/calendarList", query: [
            URLQueryItem(name: "minAccessRole", value: "reader"),
            URLQueryItem(name: "showHidden", value: "false"),
            URLQueryItem(name: "maxResults", value: Self.calendarListLimit),
        ])
        return try CalendarParser.calendars(from: try await requests.send(url))
    }

    func upcomingEvents(calendarID: String?, query: String?, withinDays: Int?) async throws -> [CalendarEvent] {
        let id = calendarID ?? Self.primary
        let now = clock()
        var items = [
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "timeMin", value: Format.isoString(now)),
            URLQueryItem(name: "maxResults", value: Self.upcomingLimit),
        ]
        if let withinDays {
            items.append(URLQueryItem(name: "timeMax", value: Format.isoString(now.addingTimeInterval(TimeInterval(withinDays) * Self.secondsPerDay))))
        }
        if let query, !query.isEmpty { items.append(URLQueryItem(name: "q", value: query)) }
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id
        let url = try RequestClient.url(Self.root + "/calendars/\(encoded)/events", query: items)
        return try CalendarParser.events(from: try await requests.send(url), calendarID: id)
    }
}

extension CalendarClient {
    func insert(_ event: AppointmentDraft) async throws -> URL? {
        let url = try RequestClient.url(Self.root + "/calendars/" + Self.primary + "/events", query: [])
        var body: [String: Any] = ["summary": event.title, "start": Self.moment(event.start, allDay: event.allDay),
                                   "end": Self.moment(event.end, allDay: event.allDay)]
        if let location = event.location { body["location"] = location }
        if let details = event.details { body["description"] = details }
        if !event.guests.isEmpty { body["attendees"] = event.guests.map { ["email": $0] } }
        let data = try await requests.send(url, method: "POST", json: body)
        let reply = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (reply?["htmlLink"] as? String).flatMap(URL.init(string:))
    }

    static func moment(_ date: Date, allDay: Bool) -> [String: String] {
        guard allDay else { return ["dateTime": Format.isoString(date)] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return ["date": String(format: dayFormat, parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)]
    }

    static let dayFormat = "%04d-%02d-%02d"
}

struct EventSaveClient: EventSavePort {
    let calendar: CalendarClient

    func save(_ event: AppointmentDraft) async throws -> URL? {
        do {
            return try await calendar.insert(event)
        } catch {
            throw GoogleFailureEngine.port(error)
        }
    }
}
