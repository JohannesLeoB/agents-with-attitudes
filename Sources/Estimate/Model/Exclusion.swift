import Foundation

enum Exclusion: String, CaseIterable, Sendable {
    case worktop
    case appliances
    case margin

    var detail: Notice { Notice("estimate.exclude.\(rawValue)") }
    var label: Notice { Notice("estimate.exclude.\(rawValue).label") }
    var hint: Notice { Notice("estimate.hint.excluded", [detail.key]) }
}
