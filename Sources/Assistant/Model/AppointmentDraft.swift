import Foundation

public struct AppointmentDraft: Codable, Sendable, Equatable {
    var title: String
    var start: Date
    var end: Date
    var allDay: Bool
    var location: String?
    var details: String?
    var guests: [String]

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
