import Foundation

/// The trade knowledge the estimator reads: words for materials, the cost model, front executions and the seed parameters.
/// Without a pack the estimator still runs and knows no words and no prices.
public struct EstimatePack: Codable, Sendable {
    public struct Rewrite: Codable, Sendable {
        let from: String
        let to: String
    }

    public struct LexiconEntry: Codable, Sendable {
        let canonical: String
        let category: String
        let emit: String?
        let surfaces: [String]
    }

    public struct Lexicon: Codable, Sendable {
        var rewrites: [Rewrite] = []
        /// Categories whose words mean a worktop or another surface priced by area.
        var worktopCategories: [String] = []
        var entries: [LexiconEntry] = []
    }

    public struct Stage: Codable, Sendable {
        let label: String
        let ratePerHour: Decimal
        let minutesPerCabinet: Double
    }

    /// A front material priced by area; the first whose materials the request names applies, one without materials is the fallback.
    public struct FrontMaterial: Codable, Sendable {
        let label: String
        let perM2: Decimal
        let materials: [String]
    }

    public struct Cost: Codable, Sendable {
        var stages: [Stage] = []
        var cabinetWidthM = 0.0
        var islandFactor = 1.0
        var laborShare: Decimal = 0
        var cabinetSurfaceM2 = 0.0
        var baseFrontHeightM = 0.0
        var tallHeightM = 0.0
        var islandMinWidthM = 0.0
        var islandFrontHeightM = 0.0
        var islandFrontSides = 0.0
        var boardPerM2: Decimal = 0
        var frontMaterials: [FrontMaterial] = []
    }

    public struct Front: Codable, Sendable {
        let id: String
        let label: String
        let multiplier: Double
        /// Few calibrated cases, so the price band stays wider.
        let thin: Bool
        /// Drawers in this execution are priced as solid wood.
        let solidDrawers: Bool
        /// Words in the request's materials that point to this front; the first front with a hit wins, one without words is the fallback.
        let signals: [String]
    }

    var name = ""
    var lexicon = Lexicon()
    var cost = Cost()
    var fronts: [Front] = []
    /// Materials whose drawers are priced as solid wood, whatever the front.
    var solidDrawerMaterials: [String] = []
    /// Seed values for the cabinet model, keyed like the estimation table's rows.
    var cabinet: [String: Double] = [:]

    public init() {}

    public static let empty = EstimatePack()

    public static func load(_ url: URL?) -> EstimatePack {
        guard let url, let data = try? Data(contentsOf: url), let pack = try? JSONDecoder().decode(EstimatePack.self, from: data) else {
            return .empty
        }
        return pack
    }
}
