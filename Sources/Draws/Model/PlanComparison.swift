import Foundation

/// How finely and how strictly two drawings are compared; the defaults come from the plan comparison of the predecessor.
public struct CompareSetup: Codable, Equatable, Sendable {
    /// Raster resolution the drawings are compared at.
    public var dpi = 60
    /// Grey difference from which a pixel counts as changed (0…255).
    public var threshold = 46.0
    /// Edge of the square cells changed pixels are counted in.
    public var cell = 4
    /// Cells a finding needs at least.
    public var minimumCells = 2
    /// Findings larger than this are split at their thinnest place.
    public var largestFinding = 45.0
    /// Scale and turn found from the spectrum count only inside these bounds and above this quality.
    public var scaleRange = [0.5, 2.0]
    public var largestTurn = 45.0
    public var turnQuality = 8.0

    public init() {}

    enum CodingKeys: String, CodingKey {
        case dpi, threshold, cell, minimumCells, largestFinding, scaleRange, largestTurn, turnQuality
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let base = CompareSetup()
        dpi = max(12, try values.decodeIfPresent(Int.self, forKey: .dpi) ?? base.dpi)
        threshold = try values.decodeIfPresent(Double.self, forKey: .threshold) ?? base.threshold
        cell = max(1, try values.decodeIfPresent(Int.self, forKey: .cell) ?? base.cell)
        minimumCells = max(1, try values.decodeIfPresent(Int.self, forKey: .minimumCells) ?? base.minimumCells)
        largestFinding = try values.decodeIfPresent(Double.self, forKey: .largestFinding) ?? base.largestFinding
        let range = try values.decodeIfPresent([Double].self, forKey: .scaleRange) ?? base.scaleRange
        scaleRange = range.count == 2 ? range : base.scaleRange
        largestTurn = try values.decodeIfPresent(Double.self, forKey: .largestTurn) ?? base.largestTurn
        turnQuality = try values.decodeIfPresent(Double.self, forKey: .turnQuality) ?? base.turnQuality
    }

    public var millimetresPerPixel: Double { 25.4 / Double(dpi) }
    public var pointsPerPixel: Double { 72 / Double(dpi) }
}

/// The inks the comparison prints its two states in, as hex; empty keeps the app's own sheet colours.
public struct CompareInks: Codable, Equatable, Sendable {
    public var older: String?
    public var newer: String?

    public init(older: String? = nil, newer: String? = nil) {
        self.older = older
        self.newer = newer
    }
}

public enum PlanChange: String, Codable, CaseIterable, Sendable {
    case added, removed, changed

    public var key: String { "draws.compare.change." + rawValue }
}

/// One place where the newer drawing differs, in raster pixels of the older page.
public struct PlanFinding: Codable, Equatable, Identifiable, Sendable {
    public var number: Int
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int
    public var change: PlanChange
    public var pixels: Int
    public var olderOnly: Int
    public var newerOnly: Int
    public var group = 0

    public var id: Int { number }

    public func rect(pointsPerPixel: Double) -> CGRect {
        CGRect(x: Double(x) * pointsPerPixel, y: Double(y) * pointsPerPixel, width: Double(width) * pointsPerPixel,
               height: Double(height) * pointsPerPixel)
    }
}

/// How the newer page is laid onto the older one: scaled and turned about its middle, then shifted back by dx, dy pixels.
public struct PlanAlignment: Codable, Equatable, Sendable {
    public var scale = 1.0
    public var degrees = 0.0
    public var dx = 0
    public var dy = 0
    public var quality = 0.0
    public var turnQuality = 0.0

    public init() {}
}

/// Findings that look alike, for example the same socket moved in several places.
public struct PlanGroup: Codable, Equatable, Identifiable, Sendable {
    public var number: Int
    public var count: Int
    public var change: PlanChange
    public var members: [Int]

    public var id: Int { number }
}

public struct PlanPagePair: Codable, Equatable, Identifiable, Sendable {
    /// Page numbers start at 1.
    public var olderPage: Int
    public var newerPage: Int?
    public var distance: Double?
    public var width: Int
    public var height: Int
    public var alignment: PlanAlignment?
    public var findings: [PlanFinding]
    public var groups: [PlanGroup]

    public var id: Int { olderPage }

    public func count(_ change: PlanChange) -> Int { findings.filter { $0.change == change }.count }
}

public struct PlanComparison: Codable, Equatable, Sendable {
    public var setup: CompareSetup
    public var olderPages: Int
    public var newerPages: Int
    public var pairs: [PlanPagePair]
    /// Newer pages no older page matched, numbered from 1.
    public var unmatchedNewer: [Int]

    public var findings: Int { pairs.reduce(0) { $0 + $1.findings.count } }
}
