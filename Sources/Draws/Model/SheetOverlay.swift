import Foundation

public struct SheetOverlay: Equatable, Sendable {
    public enum Look: String, CaseIterable, Sendable {
        case tracing, curtain

        public var key: String { "draws.overlay.look." + rawValue }
    }

    public var older: URL
    public var newer: URL
    public var olderPage = 0
    public var newerPage = 0
    public var scale = 1.0
    public var degrees = 0.0
    public var shiftX = 0.0
    public var shiftY = 0.0
    public var comparison: PlanComparison?
    public var comparing = false
    public var unreadable = false
    public var failure: PlanCompareError?
    public var pair = 0
    public var finding: Int?
    public var filter: PlanChange?
    public var picking = false
    public var look = Look.tracing
    public var curtain = 0.5

    public static let curtainStops = [0, 0.5, 1.0]
    public static let alignmentPicks = 4
    private static let stopTolerance = 0.001

    public static func curtainStop(near share: Double) -> Double {
        curtainStops.min { abs($0 - share) < abs($1 - share) } ?? share
    }

    public func curtainStop(forward: Bool) -> Double? {
        forward ? Self.curtainStops.first { $0 > curtain + Self.stopTolerance } : Self.curtainStops.last { $0 < curtain - Self.stopTolerance }
    }

    public init(older: URL, newer: URL) {
        self.older = older
        self.newer = newer
    }

    public mutating func take(_ result: PlanComparison) {
        comparison = result
        comparing = false
        pair = 0
        finding = nil
        choose(pair: 0)
    }

    public mutating func choose(pair index: Int) {
        guard let comparison, comparison.pairs.indices.contains(index) else { return }
        pair = index
        olderPage = comparison.pairs[index].olderPage - 1
        newerPage = (comparison.pairs[index].newerPage ?? 1) - 1
        finding = nil
        settle()
    }

    public mutating func settle() {
        let found = shownPair?.alignment
        let points = comparison?.setup.pointsPerPixel ?? 1
        scale = found?.scale ?? 1
        degrees = found?.degrees ?? 0
        shiftX = -Double(found?.dx ?? 0) * points
        shiftY = -Double(found?.dy ?? 0) * points
    }

    public var settledShift: (x: Double, y: Double)? {
        guard let found = shownPair?.alignment, let points = comparison?.setup.pointsPerPixel else { return nil }
        return (-Double(found.dx) * points, -Double(found.dy) * points)
    }

    public static func pair(_ urls: [URL]) -> SheetOverlay? {
        let sorted = urls.prefix(2).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard sorted.count == 2 else { return nil }
        return SheetOverlay(older: sorted[0], newer: sorted[1])
    }

    public mutating func swap() {
        (older, newer) = (newer, older)
        (olderPage, newerPage) = (newerPage, olderPage)
        scale = 1
        degrees = 0
        shiftX = 0
        shiftY = 0
        comparison = nil
        pair = 0
        finding = nil
    }

    public var shownPair: PlanPagePair? {
        guard let comparison, comparison.pairs.indices.contains(pair) else { return nil }
        return comparison.pairs[pair]
    }

    public var shownFindings: [PlanFinding] {
        (shownPair?.findings ?? []).filter { filter == nil || $0.change == filter }
    }

    public var nextFinding: PlanFinding? { step(1) }

    public var previousFinding: PlanFinding? { step(-1) }

    private func step(_ by: Int) -> PlanFinding? {
        let list = shownFindings
        guard !list.isEmpty else { return nil }
        guard let index = list.firstIndex(where: { $0.number == finding }) else { return by > 0 ? list.first : list.last }
        return list[(index + by + list.count) % list.count]
    }

    public var findingPlace: Int {
        (shownFindings.firstIndex { $0.number == finding } ?? -1) + 1
    }
}
