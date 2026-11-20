import Foundation

struct BottomUpCostEngine: Sendable {
    func estimate(components: [EstimateComponent]) -> BottomUpEstimate {
        var cabinets = 0.0
        var frontArea = 0.0
        let materials = components.reduce(into: Set<String>()) { $0.formUnion($1.materials) }

        for component in components {
            switch component.componentClass {
            case .kitchenRun:
                cabinets += component.quantity / CostModel.cabinetWidthM
                frontArea += component.quantity * CostModel.baseFrontHeightM
            case .baseUnit:
                let width = component.widthM ?? (component.unit == .piece ? CostModel.cabinetWidthM : component.quantity)
                cabinets += max(1.0, width / CostModel.cabinetWidthM)
                frontArea += width * CostModel.baseFrontHeightM
            case .tallCabinetBlock:
                let width = component.widthM ?? component.quantity
                let height = component.heightM ?? 2.0
                cabinets += max(1.0, width / CostModel.cabinetWidthM)
                frontArea += width * height
            case .island:
                let width = component.widthM ?? (component.unit == .squareMetre ? max(1.2, component.quantity.squareRoot()) : component.quantity)
                cabinets += (width / CostModel.cabinetWidthM) * CostModel.islandFactor
                frontArea += width * 0.9 * 1.5
            default:
                continue
            }
        }

        guard cabinets > 0 else {
            return BottomUpEstimate(laborNet: 0, materialNet: 0, total: 0, cabinetEquivalents: 0,
                                    frontAreaM2: 0, stageBreakdown: [], assumptions: [])
        }

        let cabinetDecimal = Decimal(finite: cabinets)
        var stageBreakdown: [StageCost] = []
        var labor = Decimal(0)
        for stage in CostModel.stages {
            let perCabinet = stage.ratePerHour * Decimal(finite: stage.minutesPerCabinet / 60)
            let cost = perCabinet * cabinetDecimal
            labor += cost
            stageBreakdown.append(StageCost(stage: stage.key, minutesPerCabinet: stage.minutesPerCabinet,
                                            ratePerHour: stage.ratePerHour, cost: cost))
        }

        let cabinetMaterial = cabinetDecimal * Decimal(finite: CostModel.cabinetSurfaceM2) * CostModel.decorBoardPerM2
        let front = CostModel.frontPrice(materials: materials)
        let frontMaterial = Decimal(finite: frontArea) * front.price
        let material = cabinetMaterial + frontMaterial

        let assumptions = [
            EstimateNote("estimate.bottomUp.cabinetEquivalent", [String(CostModel.cabinetWidthM)]),
            EstimateNote("estimate.bottomUp.labor", [EstimateNote.amount(CostModel.laborPerCabinet)]),
            EstimateNote("estimate.bottomUp.cabinetMaterial", [String(CostModel.cabinetSurfaceM2), EstimateNote.amount(CostModel.decorBoardPerM2)]),
            EstimateNote("estimate.bottomUp.front", [front.materialKey, EstimateNote.amount(front.price), EstimateNote.fixed(frontArea, digits: 1)]),
            EstimateNote("estimate.bottomUp.floor"),
        ]
        return BottomUpEstimate(laborNet: labor, materialNet: material, total: labor + material,
                                cabinetEquivalents: cabinets, frontAreaM2: frontArea,
                                stageBreakdown: stageBreakdown, assumptions: assumptions)
    }
}
