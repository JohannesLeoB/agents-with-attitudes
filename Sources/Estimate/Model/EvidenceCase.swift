import Foundation

struct EvidenceCase: Equatable, Identifiable, Sendable {
    var id: String { priceAnchorID }
    let priceAnchorID: String
    let sourceFile: String
    let page: Int
    let project: String
    let component: String
    let scope: String
    let confidence: Double
    let netPrice: Decimal
    let unitPrice: Decimal?
    let quote: String
    let risksExcluded: [EstimateNote]
}
