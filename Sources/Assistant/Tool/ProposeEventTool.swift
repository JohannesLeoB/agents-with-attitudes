import Foundation

public struct ProposeEventTool: ToolPort {
    static let defaultMinutes = 60
    static let minimumMinutes = 5

    public init() {}

    public static let toolName = "propose_event"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .calendar }
    public var kit: ToolKit { .calendar }
    public var parameters: [ToolParameter] {
        [
            ToolParameter("title", required: true), ToolParameter("start", required: true),
            ToolParameter("duration", kind: .integer), ToolParameter("location"), ToolParameter("notes"),
            ToolParameter("guests"),
        ]
    }

    static func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ListingEngine.timeZone
        return calendar
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let title = input.text("title")
        guard title.isEmpty == false else { return .failure("assistant.appointment.noTitle") }
        guard let moment = input.dateTime("start") else { return .failure("assistant.appointment.badStart") }
        let parsed = (start: moment.date, allDay: !moment.hasTime)
        let minutes = input.integer("duration") ?? Self.defaultMinutes
        let end: Date = parsed.allDay
            ? Self.calendar().date(byAdding: .day, value: 1, to: parsed.start) ?? parsed.start
            : parsed.start.addingTimeInterval(TimeInterval(max(minutes, Self.minimumMinutes) * 60))
        let guests = input.text("guests").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.contains("@") }
        let draft = AppointmentDraft(title: title, start: parsed.start, end: end, allDay: parsed.allDay,
                                     location: input.optionalText("location"), details: input.optionalText("notes"), guests: guests)
        return ToolResult(.make("assistant.appointment.ready", title),
                          cards: [.proposal(Proposal(action: .event(draft), title: title, detail: draft.location))])
    }
}
