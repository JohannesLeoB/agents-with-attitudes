import Foundation

public protocol EstimatePort: AnyObject, Sendable {
    func estimate(projectID: String?, text: String, override: EstimateOverride) async throws -> CostEstimate
}

public protocol AnchorRowsPort: Sendable {
    func fetchAnchorRows() async throws -> [[String: String]]
}

public protocol ArticlePricePort: Sendable {
    func purchaseNet(matching term: String) async -> Double?
}

/// The estimation table's values by key; the estimator lays them over its pack's seed.
public protocol CabinetParameterPort: Sendable {
    func parameters() async -> [String: Double]?
}

protocol LearningLedgerPort: FactorPort {
    func saveSession(from result: EstimateResult) throws -> EstimateSession
    func appendAdjustment(sessionID: String, percentDelta: Double, euroDelta: Decimal?, reason: AdjustmentReason, target: AdjustmentTarget, learn: Bool, note: String) throws -> EstimateAdjustment
    func promoteCalibration(candidateID: String) throws -> ActiveFactor
    func saveCabinetSnapshot(sessionID: String, snapshot: [String: Double]) throws
    func appendCabinetAdjustment(sessionID: String, target: CabinetCalibrationTarget, observedValue: Double, reason: AdjustmentReason, note: String, learn: Bool) throws -> CabinetAdjustment
    func summary() throws -> LearningSummary
}

protocol FactorPort: Sendable {
    func activeFactors() throws -> [ActiveFactor]
}

public protocol PriceAnchorPort: Sendable {
    func activeAnchors() throws -> [CandidateReleaseDecision]
}
