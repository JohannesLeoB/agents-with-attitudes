import Foundation

enum CostModel {
    struct Stage: Sendable {
        let key: String
        let ratePerHour: Decimal
        let minutesPerCabinet: Double
    }

    static let stages: [Stage] = [
        Stage(key: "estimate.stage.preparation", ratePerHour: 104, minutesPerCabinet: 60),
        Stage(key: "estimate.stage.cutting", ratePerHour: 100, minutesPerCabinet: 15),
        Stage(key: "estimate.stage.edging", ratePerHour: 95, minutesPerCabinet: 30),
        Stage(key: "estimate.stage.cnc", ratePerHour: 115, minutesPerCabinet: 20),
        Stage(key: "estimate.stage.bench", ratePerHour: 85, minutesPerCabinet: 60),
        Stage(key: "estimate.stage.stock", ratePerHour: 85, minutesPerCabinet: 10),
        Stage(key: "estimate.stage.loading", ratePerHour: 85, minutesPerCabinet: 30),
        Stage(key: "estimate.stage.installation", ratePerHour: 82, minutesPerCabinet: 120),
    ]

    static let cabinetWidthM = 0.6
    static let islandFactor = 1.6
    static let laborShare: Decimal = Decimal(string: "0.42")!
    static let cabinetSurfaceM2 = 2.93
    static let baseFrontHeightM = 0.72

    static let decorBoardPerM2: Decimal = Decimal(string: "9.02")!
    static let decorFrontPerM2: Decimal = Decimal(string: "14.02")!
    static let mdfPerM2: Decimal = Decimal(string: "16.56")!
    static let veneerBoardPerM2: Decimal = Decimal(string: "21.90")!
    static let preLacqueredPerM2: Decimal = Decimal(string: "27.55")!
    static let linoleumFrontPerM2: Decimal = Decimal(string: "45.00")!

    static var laborPerCabinet: Decimal {
        stages.reduce(Decimal(0)) { $0 + $1.ratePerHour * Decimal(finite: $1.minutesPerCabinet / 60) }
    }

    static func frontPrice(materials: Set<String>) -> (price: Decimal, materialKey: String) {
        if materials.contains("furnier") || materials.contains("eiche") || materials.contains("nussbaum")
            || materials.contains("massivholz") || materials.contains("esche") || materials.contains("ahorn") {
            return (veneerBoardPerM2, "estimate.frontMaterial.veneer")
        }
        if materials.contains("lack") || materials.contains("fenix") {
            return (preLacqueredPerM2, "estimate.frontMaterial.lacquer")
        }
        if materials.contains("linoleum") {
            return (linoleumFrontPerM2, "estimate.frontMaterial.linoleum")
        }
        if materials.contains("mdf") {
            return (mdfPerM2, "estimate.frontMaterial.mdf")
        }
        return (decorFrontPerM2, "estimate.frontMaterial.decor")
    }
}
