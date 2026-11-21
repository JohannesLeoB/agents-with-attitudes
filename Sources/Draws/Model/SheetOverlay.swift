import Foundation

/// Two drawings of the same room laid on each other like tracing paper: lines only the older one has, lines only the newer
/// one has, and what both share.
public struct SheetOverlay: Equatable, Sendable {
    public var older: URL
    public var newer: URL
    public var olderPage = 0
    public var newerPage = 0
    /// How the newer drawing lies on the older one, in points of the older page: scaled and turned about its middle, then shifted.
    public var scale = 1.0
    public var degrees = 0.0
    public var shiftX = 0.0
    public var shiftY = 0.0
    public var showsOlder = true
    public var showsNewer = true
    /// What the comparison found; it lays the newer page roughly onto the older one, the shift above refines that by hand.
    public var comparison: PlanComparison?
    public var comparing = false
    public var unreadable = false
    /// The page pair on the table, as an index into the comparison's pairs.
    public var pair = 0
    public var finding: Int?
    public var filter: PlanChange?
    public var marks = true
    /// Clicks lay the newer drawing on the older one: a point in the older, the same point in the newer; a second pair sets scale and turn.
    public var picking = false

    public init(older: URL, newer: URL) {
        self.older = older
        self.newer = newer
    }

    /// Takes a fresh comparison and shows its first page pair.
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

    /// The newer drawing back where the comparison laid it, or straight on the older one.
    public mutating func settle() {
        let found = shownPair?.alignment
        let points = comparison?.setup.pointsPerPixel ?? 1
        scale = found?.scale ?? 1
        degrees = found?.degrees ?? 0
        shiftX = -Double(found?.dx ?? 0) * points
        shiftY = -Double(found?.dy ?? 0) * points
    }

    /// Where the comparison laid the newer drawing, for dragging to snap to.
    public var settledShift: (x: Double, y: Double)? {
        guard let found = shownPair?.alignment, let points = comparison?.setup.pointsPerPixel else { return nil }
        return (-Double(found.dx) * points, -Double(found.dy) * points)
    }

    /// The first two files, ordered by name, so dated names and V1/V2 lie in the order they were drawn.
    public static func pair(_ urls: [URL]) -> SheetOverlay? {
        let sorted = urls.prefix(2).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard sorted.count == 2 else { return nil }
        return SheetOverlay(older: sorted[0], newer: sorted[1])
    }

    public mutating func swap() {
        (older, newer) = (newer, older)
        (olderPage, newerPage) = (newerPage, olderPage)
        (showsOlder, showsNewer) = (showsNewer, showsOlder)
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

    /// Findings of the page pair on the table that pass the filter.
    public var shownFindings: [PlanFinding] {
        (shownPair?.findings ?? []).filter { filter == nil || $0.change == filter }
    }

    /// The finding after the chosen one, round again at the end.
    public var nextFinding: PlanFinding? {
        let list = shownFindings
        guard !list.isEmpty else { return nil }
        let index = list.firstIndex { $0.number == finding }.map { ($0 + 1) % list.count } ?? 0
        return list[index]
    }
}
