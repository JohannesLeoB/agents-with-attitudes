import Foundation

public struct ListTimeEntriesTool: ToolPort {
    private let time: any TimeEntryPort

    public init(time: any TimeEntryPort) {
        self.time = time
    }

    public static let toolName = "list_time_entries"

    public var name: String { Self.toolName }
    public var access: ToolAccess { .read }
    public var privacy: PrivacyCategory { .time }
    public var readsForeignText: Bool { true }
    public var kit: ToolKit { .time }
    public var parameters: [ToolParameter] { [ToolParameter("period")] }

    public func run(_ input: ToolInput, scope: ToolScope) async -> ToolResult {
        let period = TimePeriod(rawValue: input.text("period").lowercased()) ?? .week
        let report = await time.report(period: period)
        if report.entries.isEmpty, let error = report.error { return .failure("assistant.time.error", error) }
        guard report.entries.isEmpty == false else {
            return ToolResult(.make("assistant.time.none", period.rawValue))
        }
        let total = report.entries.reduce(0) { $0 + $1.seconds }
        let rows: [Phrase] = report.entries.prefix(ListingEngine.rowLimit).map { entry in
            var parts: [Phrase] = [.raw("\u{2022} \(ListingEngine.day(entry.start))"), .raw(entry.customer), .raw(entry.service),
                                   ListingEngine.duration(entry.seconds)]
            if let note = entry.note, note.isEmpty == false { parts.append(.raw(note)) }
            return .join(parts, " | ")
        }
        return ToolResult(lines: [.make("assistant.time.header." + period.rawValue, ListingEngine.hours(total))]
            + ListingEngine.clip(rows, total: report.entries.count))
    }
}
