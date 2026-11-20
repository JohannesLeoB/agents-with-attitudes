import Foundation

public struct SuggestEventLinkTool: ToolPort {
    public init() {}

    public static let toolName = "suggest_event_link"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .calendar }
    public var kit: ToolKit { .calendar }
    public var manifestID: String { "CALENDAR_SUGGEST" }
    public var parameters: [ToolParameter] {
        [ToolParameter("title", required: true), ToolParameter("date"), ToolParameter("notes")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let title = input.text("title")
        guard title.isEmpty == false else { return .failure("assistant.event.noTitle") }
        var items = [URLQueryItem(name: "action", value: "TEMPLATE"), URLQueryItem(name: "text", value: title)]
        if let raw = input.optionalText("date"), let dates = Self.dates(from: raw) {
            items.append(URLQueryItem(name: "dates", value: dates))
        }
        if let notes = input.optionalText("notes") { items.append(URLQueryItem(name: "details", value: notes)) }
        var components = URLComponents(string: "https://calendar.google.com/calendar/render")
        components?.queryItems = items
        let url = components?.url?.absoluteString ?? "https://calendar.google.com/calendar/render?action=TEMPLATE"
        return ToolResult(.make("assistant.event.linkReady", title), cards: [.calendarLink(url: url)])
    }

    static func dates(from raw: String) -> String? {
        guard let moment = ToolInput.moment(raw) else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = ListingEngine.timeZone
        formatter.dateFormat = moment.hasTime ? "yyyyMMdd'T'HHmmss" : "yyyyMMdd"
        let end = moment.hasTime ? moment.date.addingTimeInterval(3600) : formatter.calendar.date(byAdding: .day, value: 1, to: moment.date)
        return formatter.string(from: moment.date) + "/" + formatter.string(from: end ?? moment.date)
    }
}
