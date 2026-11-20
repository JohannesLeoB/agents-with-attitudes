import Foundation

struct EstimateResult: Equatable, Sendable {
    let request: EstimateInput
    let lines: [EstimateLine]
    let baseTotalRange: PriceRange
    let totalRange: PriceRange
    let baseLaborValue: Decimal
    let laborValue: Decimal
    let calibrationApplications: [AppliedFactor]
    let confidence: Double
    let evidence: [EvidenceCase]
    let dataGaps: [EstimateNote]
    let excludedRisks: [EstimateNote]
    let scopeNotes: [EstimateNote]
    let bottomUpCost: BottomUpEstimate?

    init(request: EstimateInput, lines: [EstimateLine], totalRange: PriceRange, laborValue: Decimal, confidence: Double, evidence: [EvidenceCase], dataGaps: [EstimateNote], excludedRisks: [EstimateNote], scopeNotes: [EstimateNote], baseTotalRange: PriceRange? = nil, baseLaborValue: Decimal? = nil, calibrationApplications: [AppliedFactor] = [], bottomUpCost: BottomUpEstimate? = nil) {
        self.bottomUpCost = bottomUpCost
        self.request = request
        self.lines = lines
        self.baseTotalRange = baseTotalRange ?? totalRange
        self.totalRange = totalRange
        self.baseLaborValue = baseLaborValue ?? laborValue
        self.laborValue = laborValue
        self.calibrationApplications = calibrationApplications
        self.confidence = confidence
        self.evidence = evidence
        self.dataGaps = dataGaps
        self.excludedRisks = excludedRisks
        self.scopeNotes = scopeNotes
    }
}
