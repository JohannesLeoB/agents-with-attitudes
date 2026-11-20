import Foundation

struct BottomUpEstimate: Equatable, Sendable {
    let laborNet: Decimal
    let materialNet: Decimal
    let total: Decimal
    let cabinetEquivalents: Double
    let frontAreaM2: Double
    let stageBreakdown: [StageCost]
    let assumptions: [EstimateNote]
}

struct StageCost: Equatable, Sendable {
    let stage: String
    let minutesPerCabinet: Double
    let ratePerHour: Decimal
    let cost: Decimal
}
