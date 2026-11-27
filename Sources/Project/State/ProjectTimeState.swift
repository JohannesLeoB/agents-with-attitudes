import Core
import Foundation
import Observation

public struct TimeBooked: Sendable, Equatable {
    public let project: String
    public let entry: String
    public let seconds: Int
    public let at: Date
}

@MainActor
@Observable
public final class ProjectTimeState {
    public private(set) var seconds: [String: Int] = [:]
    public private(set) var failed: Set<String> = []
    public private(set) var choices: [LinkChoice]?
    public private(set) var services: [LinkChoice]?
    public private(set) var choicesFailed = false
    public private(set) var booking: Set<String> = []
    public private(set) var booked: TimeBooked?
    public private(set) var bookFailed = false
    public private(set) var removeFailed = false
    public private(set) var servicesFailed = false
    public var service: String?
    public var billable = true
    @ObservationIgnored private let projects: ProjectsState
    @ObservationIgnored private let port: @MainActor () -> (any ProjectTimePort)?
    @ObservationIgnored private let clock: @MainActor () -> Date

    public init(projects: ProjectsState, clock: @escaping @MainActor () -> Date = { Date() },
                port: @escaping @MainActor () -> (any ProjectTimePort)?) {
        self.projects = projects
        self.clock = clock
        self.port = port
    }

    public var connected: Bool { port() != nil }

    public func link(of project: Project) -> ProjectLink? {
        project.facts.link(ProjectLink.time)
    }

    public func load(_ project: Project) async {
        guard let port = port(), let link = link(of: project) else { return }
        do {
            seconds[project.id] = try await port.seconds(in: link.id)
            failed.remove(project.id)
        } catch {
            Log.failure("ProjectTimeUnloaded", detail: String(describing: error))
            failed.insert(project.id)
        }
        await loadServices()
    }

    public func loadChoices() async {
        guard let port = port(), choices == nil else { return }
        do {
            choices = try await port.projects()
            choicesFailed = false
        } catch {
            Log.failure("ProjectTimeChoicesUnloaded", detail: String(describing: error))
            choicesFailed = true
        }
    }

    public func choose(_ choice: LinkChoice, for project: Project) async {
        guard let port = port() else { return }
        let link = ProjectLink(service: port.service, kind: ProjectLink.time, id: choice.id, name: choice.name, origin: "chosen",
                               chosen: Format.isoString(clock()))
        let saved = await projects.change(project.id) { facts in
            facts.links.removeAll { $0.kind == ProjectLink.time }
            facts.links.append(link)
        }
        guard saved, let current = projects.project(project.id) else { return }
        await load(current)
    }

    public func book(_ duration: Int, text: String, in project: Project) async -> Bool {
        guard let port = port(), let link = link(of: project), let service, duration > 0, !booking.contains(project.id) else { return false }
        let end = clock()
        let entry = TimeBooking(project: link.id, service: service, start: end.addingTimeInterval(-TimeInterval(duration)), end: end,
                                text: text.trimmingCharacters(in: .whitespacesAndNewlines), billable: billable)
        booking.insert(project.id)
        defer { booking.remove(project.id) }
        do {
            let id = try await port.book(entry)
            seconds[project.id, default: 0] += duration
            booked = TimeBooked(project: project.id, entry: id, seconds: duration, at: clock())
            bookFailed = false
            return true
        } catch {
            Log.failure("ProjectTimeUnbooked", detail: String(describing: error))
            bookFailed = true
            return false
        }
    }

    public func undo() async {
        guard let done = booked, let port = port() else { return }
        booked = nil
        do {
            try await port.remove(done.entry)
            seconds[done.project, default: done.seconds] -= done.seconds
        } catch {
            Log.failure("ProjectTimeNotRemoved", detail: String(describing: error))
            removeFailed = true
        }
    }

    public func dismiss() {
        booked = nil
        bookFailed = false
        removeFailed = false
    }

    public func loadServices() async {
        guard let port = port(), services == nil else { return }
        do {
            services = try await port.services()
            servicesFailed = false
        } catch {
            Log.failure("ProjectTimeServicesUnloaded", detail: String(describing: error))
            servicesFailed = true
        }
    }
}
