import Foundation

public struct ListEventsTool: ToolPort {
    static let defaultDays = 14

    private let calendar: any CalendarPort

    public init(calendar: any CalendarPort) {
        self.calendar = calendar
    }

    public static let toolName = "list_events"

    public var name: String { Self.toolName }
    public var readsForeignText: Bool { true }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .calendar }
    public var kit: ToolKit { .calendar }
    public var manifestID: String { "CALENDAR_LIST" }
    public var parameters: [ToolParameter] {
        [ToolParameter("query"), ToolParameter("within_days", kind: .integer)]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let query = input.optionalText("query")
        let days = input.integer("within_days") ?? Self.defaultDays
        var teamFailed = false
        if calendar.hasTeamCalendars {
            do {
                let across = try await acrossCalendars(query: query, days: days)
                return result(across.entries, days: days, ownOnly: false, missing: across.missing)
            } catch PortFailure.notConnected {
                return .notConnected("google")
            } catch {
                teamFailed = true
            }
        }
        do {
            let events = try await calendar.events(calendarID: nil, query: query, withinDays: days)
            return result(events, days: days, ownOnly: teamFailed)
        } catch PortFailure.notConnected {
            return .notConnected("google")
        } catch {
            return .failure("assistant.calendar.failed", PortFailure.detail(of: error))
        }
    }

    private func result(_ events: [CalendarEntry], days: Int, ownOnly: Bool, missing: [String] = []) -> ToolResult {
        var lines: [Phrase] = events.isEmpty ? [.make("assistant.calendar.empty", String(days))] : events.map(Self.row)
        if ownOnly { lines += [.raw(""), .make("assistant.calendar.ownOnly")] }
        if !missing.isEmpty { lines += [.raw(""), .make("assistant.calendar.partial", missing.joined(separator: ", "))] }
        return ToolResult(lines: lines)
    }

    static func row(_ event: CalendarEntry) -> Phrase {
        let when: Phrase
        if let start = event.startsAt {
            when = event.isAllDay
                ? .join([.raw(ListingEngine.day(start, in: .gmt) + " "), .make("assistant.calendar.allDay")], "")
                : .raw(ListingEngine.dateTime(start))
        } else {
            when = .make("assistant.common.noDate")
        }
        var parts: [Phrase] = [.raw("\u{2022} \(event.title) \u{2014} "), when]
        if let place = event.location { parts.append(.raw(" @ \(place)")) }
        if event.calendarTitle.isEmpty == false { parts.append(.raw(" [\(event.calendarTitle)]")) }
        return .join(parts, "")
    }

    private func acrossCalendars(query: String?, days: Int) async throws -> (entries: [CalendarEntry], missing: [String]) {
        let calendars = try await calendar.calendars()
        let port = calendar
        var perCalendar: [[CalendarEntry]] = []
        var failure: (any Error)?
        var missing: [String] = []
        await withTaskGroup(of: (String, Result<[CalendarEntry], any Error>).self) { group in
            for ref in calendars {
                group.addTask {
                    do {
                        let raw = try await port.events(calendarID: ref.id, query: query, withinDays: days)
                        return (ref.title, .success(raw.map { entry in
                            var copy = entry
                            copy.calendarTitle = ref.title
                            return copy
                        }))
                    } catch {
                        return (ref.title, .failure(error))
                    }
                }
            }
            for await (title, part) in group {
                switch part {
                case .success(let entries): perCalendar.append(entries)
                case .failure(let error):
                    failure = failure ?? error
                    missing.append(title)
                }
            }
        }
        if let failure, perCalendar.isEmpty { throw failure }
        return (Self.merge(perCalendar), missing.sorted())
    }

    static func merge(_ perCalendar: [[CalendarEntry]]) -> [CalendarEntry] {
        perCalendar.flatMap { $0 }.sorted { lhs, rhs in
            switch (lhs.startsAt, rhs.startsAt) {
            case let (left?, right?): return left == right ? lhs.id < rhs.id : left < right
            case (nil, _?): return false
            case (_?, nil): return true
            case (nil, nil): return lhs.id < rhs.id
            }
        }
    }
}
