import Foundation

struct CabinetEstimate: Equatable, Sendable {
    let range: PriceRange
    let fixedCost: Decimal
    let travel: Decimal
    let variable: Decimal
    let drawers: Decimal
    let installationShare: Decimal
    let furnitureWithoutInstallation: Decimal
    let cabinetCount: Int
    let frontExecution: FrontExecution
    let assumptions: [EstimateNote]
    let excludes: [Exclusion]
    let parameterSnapshot: [String: Double]
}
