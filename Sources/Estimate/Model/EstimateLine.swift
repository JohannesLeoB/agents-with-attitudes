import Foundation

struct EstimateLine: Equatable, Identifiable, Sendable {
    let id: UUID
    let component: EstimateComponent
    let priceRange: PriceRange
    let evidence: [EvidenceCase]
    let rationale: EstimateNote
}
