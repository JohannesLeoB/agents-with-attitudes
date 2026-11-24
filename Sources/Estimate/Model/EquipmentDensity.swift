import Foundation

enum EquipmentDensity: String, Equatable, Sendable, CaseIterable {
    case none
    case low
    case medium
    case high
    case veryHigh = "very_high"
    case unknown

    init(rawCorpus: String) {
        let key = rawCorpus.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch key {
        case "none": self = .none
        case "low": self = .low
        case "medium": self = .medium
        case "high": self = .high
        case "very_high", "veryhigh": self = .veryHigh
        default: self = .unknown
        }
    }

    var level: Int? {
        switch self {
        case .none: 0
        case .low: 1
        case .medium: 2
        case .high: 3
        case .veryHigh: 4
        case .unknown: nil
        }
    }

    /// The density of drawers per running metre against the pack's band ends; without bands it is unknown.
    static func classify(drawersPerLfm value: Double?, bands: [Double]) -> EquipmentDensity {
        guard let value, value >= 0, !bands.isEmpty else { return .unknown }
        if value == 0 { return .none }
        let steps: [EquipmentDensity] = [.low, .medium, .high]
        for (index, end) in bands.prefix(steps.count).enumerated() where value <= end { return steps[index] }
        return .veryHigh
    }

    static func classifyQuery(drawerCount: Int, lengthM: Double?, bands: [Double]) -> EquipmentDensity {
        guard drawerCount > 0, let lengthM, lengthM > 0 else { return .unknown }
        return classify(drawersPerLfm: Double(drawerCount) / lengthM, bands: bands)
    }

    func isHardIncompatible(with other: EquipmentDensity) -> Bool {
        guard let selfLevel = level, let otherLevel = other.level else { return false }
        return abs(selfLevel - otherLevel) >= 2
    }
}
