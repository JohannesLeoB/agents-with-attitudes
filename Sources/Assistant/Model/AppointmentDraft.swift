import Foundation

public struct AppointmentDraft: Codable, Sendable, Equatable {
    public var title: String
    public var start: Date
    public var end: Date
    public var allDay: Bool
    public var location: String?
    public var details: String?
    public var guests: [String]

    init(title: String, start: Date, end: Date, allDay: Bool = false, location: String? = nil,
         details: String? = nil, guests: [String] = []) {
        self.title = title
        self.start = start
        self.end = end
        self.allDay = allDay
        self.location = location
        self.details = details
        self.guests = guests
    }
}
