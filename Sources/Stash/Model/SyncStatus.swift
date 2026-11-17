import Chrome
import Core
import Foundation

public enum SyncStatus: Equatable, Sendable {
    case idle(last: Date?)
    case pulling(rows: Int)
    case ready(SyncSummary)
    case applied(SyncSummary, at: Date)
    case failed(SourceFailure, at: Date)
    case offline(since: Date)
    case waiting(until: Date)

    public var alert: Bool {
        switch self {
        case .ready, .applied, .failed: true
        default: false
        }
    }

    public var failing: Bool {
        switch self {
        case .failed, .offline, .waiting: true
        default: false
        }
    }

    public var isPulling: Bool {
        if case .pulling = self { return true }
        return false
    }

    public func hint(_ appearance: Appearance) -> String? {
        switch self {
        case .idle: nil
        case .pulling(let rows): rows > 0 ? appearance.format("stash.sync.pulling.rows", StashText.grouped(rows)) : appearance.string("stash.sync.pulling")
        case .ready(let summary): summary.text(appearance)
        case .applied(let summary, let at): appearance.format("stash.sync.applied", Self.clock(at), summary.text(appearance))
        case .failed(let failure, _): appearance.format(failure.key, arguments: failure.arguments)
        case .offline(let since): appearance.format("stash.sync.offline", Self.clock(since))
        case .waiting(let until): appearance.format("stash.sync.waiting", Self.clock(until))
        }
    }

    public static func clock(_ date: Date) -> String {
        let locale = Format.locale(of: .main)
        return Calendar.current.isDateInToday(date)
            ? date.formatted(.dateTime.hour().minute().locale(locale))
            : Format.day(date, locale: locale, time: true)
    }
}
