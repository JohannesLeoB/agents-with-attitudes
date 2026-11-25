import Foundation

/// Labor and material per cabinet as the pack prices them.
struct CostModel: Sendable {
    let cost: EstimatePack.Cost

    init(_ cost: EstimatePack.Cost) {
        self.cost = cost
    }

    var cabinetWidthM: Double { cost.cabinetWidthM }
    var islandFactor: Double { cost.islandFactor }
    var laborShare: Decimal { cost.laborShare }

    var laborPerCabinet: Decimal {
        cost.stages.reduce(Decimal(0)) { $0 + $1.ratePerHour * Decimal(finite: $1.minutesPerCabinet / 60) }
    }

    /// How many cabinets of the pack's width a length holds.
    func cabinets(in widthM: Double) -> Double {
        cabinetWidthM > 0 ? widthM / cabinetWidthM : 0
    }

    func frontPrice(materials: Set<String>) -> (price: Decimal, label: String) {
        let chosen = cost.frontMaterials.first { !$0.materials.isEmpty && !materials.isDisjoint(with: $0.materials) }
            ?? cost.frontMaterials.first { $0.materials.isEmpty }
        return (chosen?.perM2 ?? 0, chosen?.label ?? "")
    }
}
