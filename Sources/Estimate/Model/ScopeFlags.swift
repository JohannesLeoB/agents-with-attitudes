import Foundation

struct ScopeFlags: Equatable, Sendable {
    var includesDelivery = false
    var includesInstallation = false
    var excludesAppliances = false
    var excludesWorktop = false
    var excludesStone = false
    var notes: [EstimateNote] = []
}
