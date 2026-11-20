import Foundation

struct EstimateFactor: Sendable, Equatable, Identifiable {
    let id: String
    let reason: AdjustmentReason
    let target: AdjustmentTarget
    let percent: Double
    let sampleCount: Int
    let status: LearningStatus

    init(id: String, reason: AdjustmentReason, target: AdjustmentTarget, percent: Double, sampleCount: Int, status: LearningStatus) {
        self.id = id
        self.reason = reason
        self.target = target
        self.percent = percent
        self.sampleCount = sampleCount
        self.status = status
    }
}
