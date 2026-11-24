import Foundation

struct BottomUpCostEngine: Sendable {
    let cost: CostModel

    func estimate(components: [EstimateComponent]) -> BottomUpEstimate {
        let model = cost.cost
        var cabinets = 0.0
        var frontArea = 0.0
        let materials = components.reduce(into: Set<String>()) { $0.formUnion($1.materials) }

        for component in components {
            switch component.componentClass {
            case .kitchenRun:
                cabinets += cost.cabinets(in: component.quantity)
                frontArea += component.quantity * model.baseFrontHeightM
            case .baseUnit:
                let width = component.widthM ?? (component.unit == .piece ? cost.cabinetWidthM : component.quantity)
                cabinets += max(1.0, cost.cabinets(in: width))
                frontArea += width * model.baseFrontHeightM
            case .tallCabinetBlock:
                let width = component.widthM ?? component.quantity
                let height = component.heightM ?? model.tallHeightM
                cabinets += max(1.0, cost.cabinets(in: width))
                frontArea += width * height
            case .island:
                let width = component.widthM ?? (component.unit == .squareMetre ? max(model.islandMinWidthM, component.quantity.squareRoot()) : component.quantity)
                cabinets += cost.cabinets(in: width) * cost.islandFactor
                frontArea += width * model.islandFrontHeightM * model.islandFrontSides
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
        for stage in model.stages {
            let perCabinet = stage.ratePerHour * Decimal(finite: stage.minutesPerCabinet / 60)
            let cost = perCabinet * cabinetDecimal
            labor += cost
            stageBreakdown.append(StageCost(stage: stage.label, minutesPerCabinet: stage.minutesPerCabinet,
                                            ratePerHour: stage.ratePerHour, cost: cost))
        }

        let cabinetMaterial = cabinetDecimal * Decimal(finite: model.cabinetSurfaceM2) * model.boardPerM2
        let front = cost.frontPrice(materials: materials)
        let frontMaterial = Decimal(finite: frontArea) * front.price
        let material = cabinetMaterial + frontMaterial

        let assumptions = [
            EstimateNote("estimate.bottomUp.cabinetEquivalent", [String(cost.cabinetWidthM)]),
            EstimateNote("estimate.bottomUp.labor", [EstimateNote.amount(cost.laborPerCabinet)]),
            EstimateNote("estimate.bottomUp.cabinetMaterial", [String(model.cabinetSurfaceM2), EstimateNote.amount(model.boardPerM2)]),
            EstimateNote("estimate.bottomUp.front", [front.label, EstimateNote.amount(front.price), EstimateNote.fixed(frontArea, digits: 1)]),
            EstimateNote("estimate.bottomUp.floor"),
        ]
        return BottomUpEstimate(laborNet: labor, materialNet: material, total: labor + material,
                                cabinetEquivalents: cabinets, frontAreaM2: frontArea,
                                stageBreakdown: stageBreakdown, assumptions: assumptions)
    }
}
