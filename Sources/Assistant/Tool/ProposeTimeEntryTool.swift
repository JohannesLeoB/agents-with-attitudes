import Foundation

public struct ProposeTimeEntryTool: ToolPort {
    private let time: any TimeBookingPort
    private let text: any TextPort

    public init(time: any TimeBookingPort, text: any TextPort) {
        self.time = time
        self.text = text
    }

    public static let toolName = "propose_time_entry"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .propose }
    public var privacy: PrivacyCategory { .time }
    public var kit: ToolKit { .time }
    public var parameters: [ToolParameter] {
        [ToolParameter("project"), ToolParameter("customer"), ToolParameter("service", required: true),
         ToolParameter("date"), ToolParameter("start", required: true), ToolParameter("end"), ToolParameter("hours", kind: .number),
         ToolParameter("text"), ToolParameter("billable")]
    }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let choices: TimeChoices
        do {
            choices = try await time.choices()
        } catch PortFailure.notConnected {
            return .notConnected("clockodo")
        } catch {
            return .failure("assistant.time.error", PortFailure.detail(of: error))
        }
        let projectName = input.text("project")
        var project: TimeChoice?
        var customer: TimeChoice?
        if projectName.isEmpty == false {
            switch Self.one(projectName, in: choices.projects) {
            case .success(let found): project = found
            case .failure(let failure): return failure.result("assistant.time.entry.project", projectName)
            }
            customer = choices.customers.first { $0.id == project?.customerID }
        } else {
            let customerName = input.text("customer")
            guard customerName.isEmpty == false else { return .failure("assistant.time.entry.noTarget") }
            switch Self.one(customerName, in: choices.customers) {
            case .success(let found): customer = found
            case .failure(let failure): return failure.result("assistant.time.entry.customer", customerName)
            }
        }
        guard let customer else { return .failure("assistant.time.entry.noTarget") }
        let serviceName = input.text("service")
        let service: TimeChoice
        switch Self.one(serviceName, in: choices.services) {
        case .success(let found): service = found
        case .failure(let failure): return failure.result("assistant.time.entry.service", serviceName)
        }
        guard let span = Self.span(day: input.optionalText("date"), start: input.text("start"), end: input.optionalText("end"),
                                   hours: input.number("hours")) else { return .failure("assistant.time.entry.badTime") }
        let note = input.optionalText("text")
        let billable = input.optionalText("billable").map { $0.lowercased() != "false" } ?? true
        let entry = TimeEntryDraft(customerID: customer.id, projectID: project?.id, serviceID: service.id, start: span.start, end: span.end,
                                   text: note, billable: billable)
        let seconds = Int(span.end.timeIntervalSince(span.start))
        let title = "\(ListingEngine.duration(seconds).render(text)) \u{00B7} \(project?.name ?? customer.name) \u{00B7} \(service.name)"
        let when = "\(ListingEngine.day(span.start)) \(ListingEngine.format(span.start, "HH:mm"))\u{2013}\(ListingEngine.format(span.end, "HH:mm"))"
        let detail = [when, note].compactMap { $0 }.joined(separator: " \u{00B7} ")
        return ToolResult(.make("assistant.time.entry.waiting", title, when),
                          cards: [.proposal(Proposal(action: .timeEntry(entry), title: title, detail: detail))])
    }

    enum Miss: Error {
        case none([String])
        case many([String])

        func result(_ key: String, _ query: String) -> ToolResult {
            switch self {
            case .none(let names): .failure(key + ".none", query, names.prefix(ListingEngine.rowLimit).joined(separator: ", "))
            case .many(let names): .failure(key + ".many", query, names.prefix(ListingEngine.rowLimit).joined(separator: ", "))
            }
        }
    }

    static func one(_ query: String, in choices: [TimeChoice]) -> Result<TimeChoice, Miss> {
        if let exact = choices.first(where: { $0.name.caseInsensitiveCompare(query) == .orderedSame }) { return .success(exact) }
        let loose = choices.filter { query.isEmpty == false && $0.name.localizedCaseInsensitiveContains(query) }
        switch loose.count {
        case 0: return .failure(.none(choices.map(\.name)))
        case 1: return .success(loose[0])
        default: return .failure(.many(loose.map(\.name)))
        }
    }

    static func span(day: String?, start: String, end: String?, hours: Double?) -> (start: Date, end: Date)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ListingEngine.timeZone
        let date = day.flatMap { ToolInput.moment($0)?.date } ?? Date()
        guard let begin = moment(start, on: date, calendar: calendar) else { return nil }
        let finish: Date?
        if let end {
            finish = moment(end, on: date, calendar: calendar)
        } else if let hours {
            finish = begin.addingTimeInterval(Measurement(value: hours, unit: UnitDuration.hours).converted(to: .seconds).value)
        } else {
            finish = nil
        }
        guard let finish, finish > begin else { return nil }
        return (begin, finish)
    }

    static func moment(_ clock: String, on day: Date, calendar: Calendar) -> Date? {
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
    }
}
