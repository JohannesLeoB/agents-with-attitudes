import Core
import Foundation
import Observation

@MainActor
@Observable
public final class ProjectMessagesState {
    public private(set) var mails: [String: [ProjectMail]] = [:]
    public private(set) var events: [String: [ProjectEvent]] = [:]
    public private(set) var eventsFailed: Set<String> = []
    @ObservationIgnored private let port: any ProjectMessagesPort

    public init(port: any ProjectMessagesPort) {
        self.port = port
    }

    public var hasMail: Bool { port.hasMail }
    public var hasCalendar: Bool { port.hasCalendar }

    public static func terms(of project: Project) -> [String] {
        let customer = project.facts.customer.isEmpty ? project.customer : project.facts.customer
        return [project.number, customer].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    public func loadMails(_ project: Project) async {
        guard port.hasMail else { return }
        mails[project.id] = await port.mails(matching: Self.terms(of: project))
    }

    public func loadEvents(_ project: Project) async {
        guard port.hasCalendar else { return }
        do {
            events[project.id] = try await port.events(matching: Self.terms(of: project))
            eventsFailed.remove(project.id)
        } catch {
            Log.failure("ProjectEventsUnloaded", detail: String(describing: error))
            eventsFailed.insert(project.id)
        }
    }
}
