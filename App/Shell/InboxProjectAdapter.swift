import Assistant
import Foundation
import Mail
import Project

@MainActor
final class InboxProjectAdapter: ProjectMessagesPort {
    let inbox: InboxState
    let calendar: @MainActor () -> (any CalendarPort)?
    private var found: [String: FoundMessage] = [:]

    init(inbox: InboxState, calendar: @escaping @MainActor () -> (any CalendarPort)?) {
        self.inbox = inbox
        self.calendar = calendar
    }

    var hasMail: Bool { !inbox.accounts.isEmpty }
    var hasCalendar: Bool { calendar() != nil }

    func message(_ id: String) -> FoundMessage? { found[id] }

    func mails(matching terms: [String]) async -> [ProjectMail] {
        var hits: [FoundMessage] = []
        for term in terms {
            for hit in await inbox.find(term, limit: Int.max) where !hits.contains(where: { $0.id == hit.id }) {
                hits.append(hit)
            }
        }
        hits.sort { ($0.summary.receivedAt ?? .distantPast) > ($1.summary.receivedAt ?? .distantPast) }
        for hit in hits { found[hit.id] = hit }
        return hits.map { hit in
            let sender = inbox.party(hit.summary)
            return ProjectMail(id: hit.id, subject: hit.summary.subject, sender: sender.name.isEmpty ? sender.address : sender.name,
                               received: hit.summary.receivedAt)
        }
    }

    func events(matching terms: [String]) async throws -> [ProjectEvent] {
        guard let port = calendar() else { return [] }
        var entries: [CalendarEntry] = []
        for term in terms {
            for entry in try await port.events(calendarID: nil, query: term, withinDays: nil) where !entries.contains(where: { $0.id == entry.id }) {
                entries.append(entry)
            }
        }
        entries.sort { ($0.startsAt ?? .distantFuture) < ($1.startsAt ?? .distantFuture) }
        return entries.map { ProjectEvent(id: $0.id, title: $0.title, start: $0.startsAt, allDay: $0.isAllDay, place: $0.location, url: $0.link) }
    }
}
