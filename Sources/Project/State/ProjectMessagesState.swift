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

    public func loadMails(_ project: Project) async {
        guard port.hasMail else { return }
        mails[project.id] = await port.mails(for: ProjectTerms(of: project))
    }

    public func loadEvents(_ project: Project) async {
        guard port.hasCalendar else { return }
        do {
            events[project.id] = try await port.events(for: ProjectTerms(of: project))
            eventsFailed.remove(project.id)
        } catch {
            Log.failure("ProjectEventsUnloaded", detail: String(describing: error))
            eventsFailed.insert(project.id)
        }
    }
}
