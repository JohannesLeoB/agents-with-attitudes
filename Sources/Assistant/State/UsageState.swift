import Core
import Foundation
import Observation

@MainActor @Observable
public final class UsageState {
    public private(set) var totals = UsageTotals()
    public private(set) var inputPrice = ""
    public private(set) var outputPrice = ""
    private(set) var now = Date()

    @ObservationIgnored private let store: any UsagePort
    @ObservationIgnored private let calendar: Calendar

    public init(store: any UsagePort, calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
        refresh()
    }

    public func refresh(now: Date = Date()) {
        self.now = now
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
        totals = store.totals(from: start)
        inputPrice = store.price(.input)
        outputPrice = store.price(.output)
    }

    public var estimate: Double? {
        UsageEngine.estimate(totals, input: inputPrice, output: outputPrice)
    }

    public var days: Int? {
        totals.since.map { UsageEngine.days(since: $0, now: now) }
    }

    @discardableResult
    public func setPrice(_ text: String, for kind: UsagePrice) -> Bool {
        var kept = text
        var saved = true
        do { try store.setPrice(text, for: kind) } catch {
            Log.failure("PriceUnsaved", detail: String(describing: error))
            kept = store.price(kind)
            saved = false
        }
        switch kind {
        case .input: inputPrice = kept
        case .output: outputPrice = kept
        }
        return saved
    }

    public func reset() {
        store.reset()
        refresh(now: now)
    }
}
