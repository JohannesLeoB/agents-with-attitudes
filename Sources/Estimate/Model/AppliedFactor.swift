import Foundation

struct AppliedFactor: Equatable, Identifiable, Sendable {
    let id: String
    let factorID: String
    let reason: AdjustmentReason
    let target: AdjustmentTarget
    let multiplier: Decimal
    let appliedDeltaNet: Decimal

    init(id: String = UUID().uuidString, factorID: String, reason: AdjustmentReason, target: AdjustmentTarget, multiplier: Decimal, appliedDeltaNet: Decimal) {
        self.id = id
        self.factorID = factorID
        self.reason = reason
        self.target = target
        self.multiplier = multiplier
        self.appliedDeltaNet = appliedDeltaNet
    }
}
