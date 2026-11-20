import Foundation

enum Exclusion: String, CaseIterable, Sendable {
    case worktop
    case appliances
    case margin

    var detail: EstimateNote { EstimateNote("estimate.exclude.\(rawValue)") }
    var label: EstimateNote { EstimateNote("estimate.exclude.\(rawValue).label") }
    var hint: EstimateNote { EstimateNote("estimate.hint.excluded", [detail.key]) }
}
