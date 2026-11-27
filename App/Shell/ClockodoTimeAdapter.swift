import Assistant
import Clockodo
import Foundation
import Project

struct ClockodoTimeAdapter: ProjectTimePort {
    let client: ClockodoClient

    var service: String { "clockodo" }

    func projects() async throws -> [LinkChoice] {
        let choices = try await client.choices()
        return choices.projects.map { project in
            LinkChoice(id: String(project.id), name: project.name,
                       place: choices.customers.first { $0.id == project.customerID }?.name ?? "")
        }
    }

    func services() async throws -> [LinkChoice] {
        try await client.choices().services.map { LinkChoice(id: String($0.id), name: $0.name, place: "") }
    }

    func seconds(in project: String) async throws -> Int {
        try await client.seconds(inProject: try Self.number(project))
    }

    func book(_ booking: TimeBooking) async throws -> String {
        let project = try Self.number(booking.project)
        guard let customer = try await client.choices().projects.first(where: { $0.id == project })?.customerID else {
            throw PortFailure.failed(booking.project)
        }
        let draft = TimeEntryDraft(customerID: customer, projectID: project, serviceID: try Self.number(booking.service),
                                   start: booking.start, end: booking.end, text: booking.text.isEmpty ? nil : booking.text,
                                   billable: booking.billable)
        return try await client.book(draft)
    }

    func remove(_ entry: String) async throws {
        try await client.removeEntry(entry)
    }

    private static func number(_ id: String) throws -> Int {
        guard let number = Int(id) else { throw PortFailure.failed(id) }
        return number
    }
}
