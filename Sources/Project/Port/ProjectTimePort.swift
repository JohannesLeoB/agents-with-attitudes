import Foundation

public struct TimeBooking: Sendable, Equatable {
    public let project: String
    public let service: String
    public let start: Date
    public let end: Date
    public let text: String
    public let billable: Bool

    public init(project: String, service: String, start: Date, end: Date, text: String, billable: Bool) {
        self.project = project
        self.service = service
        self.start = start
        self.end = end
        self.text = text
        self.billable = billable
    }
}

public protocol ProjectTimePort: Sendable {
    var service: String { get }
    func projects() async throws -> [LinkChoice]
    func services() async throws -> [LinkChoice]
    func seconds(in project: String) async throws -> Int
    func book(_ booking: TimeBooking) async throws -> String
    func remove(_ entry: String) async throws
}
