import Foundation

struct PairValue: Equatable, Sendable {
    enum State: Equatable, Sendable { case same, differs, unknown }

    let a: Double?
    let b: Double?

    var state: State {
        guard let a, let b else { return .unknown }
        return a == b ? .same : .differs
    }
}

struct PairComparison: Equatable, Sendable {
    let voltage: PairValue
    let current: PairValue
    let links: [StockLink]
}

enum StockPairEngine {
    static func compare(_ a: StockDetail, _ b: StockDetail, links: [StockLink]) -> PairComparison {
        PairComparison(voltage: PairValue(a: a.voltageV, b: b.voltageV),
                       current: PairValue(a: a.currentA, b: b.currentA),
                       links: links.filter { $0.position == b.position })
    }

    static func number(_ value: Double?) -> String? {
        guard let value else { return nil }
        if value.isFinite, abs(value) < 1e15, value == value.rounded() { return String(Int(value)) }
        return String(value)
    }
}
