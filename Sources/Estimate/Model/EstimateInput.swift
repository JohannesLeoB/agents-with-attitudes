import Foundation

struct EstimateInput: Equatable, Sendable {
    let rawText: String
    var components: [EstimateComponent]
    var materials: Set<String>
    var scope: ScopeFlags
}
