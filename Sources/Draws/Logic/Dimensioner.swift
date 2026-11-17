import Foundation

public struct Dimension: Sendable, Equatable {
    public var from: Double
    public var to: Double
    public var offsetPaper: Double
    public var text: String
    public var horizontal: Bool
    public var total: Bool
}

enum Dimensioner {
    static func chain(edges: [Double], fixed: [Double] = [], datum: Double? = nil, scale n: Double,
                      minPaperLen: Double, tolerance: Double = 0.5, joint: Double = 0,
                      baseOffset: Double, step: Double, horizontal: Bool) -> [Dimension] {
        guard n.isFinite, n > 0 else { return [] }
        let clamp = { (v: Double) in min(Validate.limit, max(-Validate.limit, v)) }
        let anchor = datum.flatMap { $0.isFinite ? clamp($0) : nil }
        var raw = edges.filter(\.isFinite).map { (value: clamp($0), fixed: false) } + fixed.filter(\.isFinite).map { (value: clamp($0), fixed: true) }
        if let anchor { raw.append((anchor, true)) }
        raw.sort { $0.value < $1.value }

        var clusters: [(value: Double, datum: Bool)] = []
        var start = -Double.infinity
        for edge in raw {
            let v = edge.value
            let isDatum = anchor.map { abs($0 - v) <= tolerance } ?? false
            if v - start <= tolerance, !clusters.isEmpty {
                if isDatum { clusters[clusters.count - 1] = (tenth(v), true) }
                if edge.fixed { clusters[clusters.count - 1].datum = true }
                continue
            }
            start = v
            clusters.append((tenth(v), isDatum || edge.fixed))
        }

        var groups: [Joint] = []
        for c in clusters {
            if joint > 0, let last = groups.last, c.value - last.high <= joint + tolerance {
                groups[groups.count - 1].high = c.value
                groups[groups.count - 1].datum = last.datum || c.datum
            } else {
                groups.append(Joint(low: c.value, high: c.value, datum: c.datum))
            }
        }
        guard groups.count > 1 else { return [] }

        let minNatural = minPaperLen * n
        var kept = [groups[0]]
        for g in groups.dropFirst().dropLast() {
            if g.low - kept[kept.count - 1].high >= minNatural || g.datum { kept.append(g) }
        }
        let last = groups[groups.count - 1]
        while kept.count > 1, last.low - kept[kept.count - 1].high < minNatural, !kept[kept.count - 1].datum {
            kept.removeLast()
        }
        kept.append(last)

        var out: [Dimension] = []
        for i in 0..<(kept.count - 1) {
            out.append(Dimension(from: kept[i].high, to: kept[i + 1].low, offsetPaper: baseOffset,
                                 text: label(kept[i + 1].low - kept[i].high), horizontal: horizontal, total: false))
        }
        if kept.count > 2 {
            out.append(Dimension(from: kept[0].low, to: kept[kept.count - 1].high, offsetPaper: baseOffset + step,
                                 text: label(kept[kept.count - 1].high - kept[0].low), horizontal: horizontal, total: true))
        }
        return out
    }

    struct Joint {
        var low: Double
        var high: Double
        var datum: Bool
    }

    static func tenth(_ v: Double) -> Double {
        (v * 10).rounded() / 10
    }

    static func label(_ v: Double) -> String {
        guard let t = Int(exactly: (v * 10).rounded()) else { return "" }
        return t % 10 == 0 ? String(t / 10) : "\(t / 10),\(abs(t % 10))"
    }
}
