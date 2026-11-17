import Foundation

public enum SyncStatus: Equatable, Sendable {
    case idle(last: Date?)
    case pulling(rows: Int)
    case ready(SyncSummary)
    case applied(SyncSummary, at: Date)
    case failed(String, at: Date)
    case offline(since: Date)
    case waiting(until: Date)

    public var alert: Bool {
        switch self {
        case .ready, .applied, .failed: true
        default: false
        }
    }

    public var isPulling: Bool {
        if case .pulling = self { return true }
        return false
    }

    public var hint: String? {
        switch self {
        case .idle: nil
        case .pulling(let rows): rows > 0 ? "Gleiche ab \u{2026} \(StashText.grouped(rows)) Zeilen" : "Gleiche ab \u{2026}"
        case .ready(let summary): summary.text
        case .applied(let summary, let at): "Abgeglichen \(Self.clock(at)), rückgängig möglich: " + summary.text
        case .failed(let text, _): text
        case .offline(let since): "offline seit \(Self.clock(since))"
        case .waiting(let until): "Quelle bremst, nächster Versuch \(Self.clock(until))"
        }
    }

    static func clock(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.day().month(.twoDigits).hour().minute())
    }
}
