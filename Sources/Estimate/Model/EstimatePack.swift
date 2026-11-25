import Core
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

    /// What it takes to weigh price evidence: words that tie an anchor to a component, caps, upcharges and score weights.
    public struct Pricing: Codable, Sendable {
        public struct MaterialRule: Codable, Sendable {
            let material: String
            /// Applied when the request names the material and the anchor does not.
            let missingFactor: Double
            let bonus: Double
            var addonBonus: Double?
        }

        public struct WordBonus: Codable, Sendable {
            let word: String
            let bonus: Double
        }

        public struct AreaFactor: Codable, Sendable {
            let materials: [String]
            let factor: Double
        }

        /// A rule-based anchor that only prices when the request names its material, per piece or by area.
        public struct RuleAnchor: Codable, Sendable {
            let id: String
            let material: String
            let byArea: Bool
        }

        public struct AnchorClass: Codable, Sendable {
            let componentClass: String
            let words: [String]
        }

        public struct Weights: Codable, Sendable {
            var atom = 0.0
            var rule = 0.0
            var material = 0.0
            var addon = 0.0
            var singleUnit = 0.0
            var densitySame = 0.0
            var densityNear = 0.0
            var alternative = 0.0
            var ruleWeight = 0.0
            var minWeight = 0.1
            var minScale = 0.0
        }

        public struct Spread: Codable, Sendable {
            var unmeasured = 0.0
            var floorSingleUnit = 0.0
            var floor = 0.0
            var max = 1.0
            var singleUnit = 0.0
            var manyFrom = 0
            var many = 0.0
            var fewFrom = 0
            var few = 0.0
            var one = 0.0
        }

        var addonMaterials: [String] = []
        var addonWords: [String] = []
        var addonAnchorWords: [String] = []
        var addonRejectWords: [String] = []
        var singleUnitWords: [String] = []
        var largeUnitWords: [String] = []
        var ruleAnchorPrefix = ""
        var alternativeWords: [String] = []
        var singleUnitAtomMax: Decimal?
        var singleUnitMin: Decimal = 0
        var logisticsMax: Decimal?
        var materials: [MaterialRule] = []
        var runWords: [WordBonus] = []
        var areaFactors: [AreaFactor] = []
        var ruleAnchors: [RuleAnchor] = []
        var weights = Weights()
        var spread = Spread()
        /// Drawers per running metre where low, medium and high density end; above the last is very high.
        var densityBands: [Double] = []
        /// Words that sort an anchor without a class into one; the first list with a hit wins.
        var anchorClasses: [AnchorClass] = []
        /// Words of sum lines in an offer, whose prices are no anchors.
        var sumWords: [String] = []
        /// Materials that make a component count for a correction aimed at the fronts.
        var frontMaterials: [String] = []
    }

    /// Hand-kept anchors the estimator starts from before any price source answers.
    public struct Seed: Codable, Sendable {
        public struct Anchor: Codable, Sendable {
            let id: String
            let component: String
            let price: Decimal
            let title: String
            let quote: String
            let componentClass: String
        }

        var project = ""
        var trade = ""
        var confidence = 0.0
        var reason = ""
        var notes = ""
        var anchors: [Anchor] = []
    }

    /// Words a request is read by: what names a run, an island, a tall block, a worktop, what the scope leaves out, and sizes beyond belief.
    public struct Request: Codable, Sendable {
        public struct SizeCaps: Codable, Sendable {
            var run: Double?
            var tall: Double?
            var island: Double?
            var islandArea: Double?
            var worktop: Double?
            var singleUnit: Double?
        }

        var kitchenWords: [String] = []
        var runUnits: [String] = []
        var lengthUnits: [String] = []
        var runWords: [String] = []
        var runSuffixes: [String] = []
        var runGuessWords: [String] = []
        var runGuessM = 0.0
        var singleUnitWords: [String] = []
        var singleUnitShort = ""
        var aggregateWords: [String] = []
        var islandWords: [String] = []
        var tallStandaloneWords: [String] = []
        var tallWords: [String] = []
        var wallWords: [String] = []
        var worktopWords: [String] = []
        var deliveryWords: [String] = []
        var installationWords: [String] = []
        var withoutDelivery: [String] = []
        var withoutInstallation: [String] = []
        var withoutAppliances: [String] = []
        var withoutWorktop: [String] = []
        var withoutStone: [String] = []
        var areaUnits: [String] = []
        var drawerWords: [String] = []
        var numberWords: [String: Int] = [:]
        var sizeCaps = SizeCaps()
    }

    var name = ""
    var lexicon = Lexicon()
    var cost = Cost()
    var fronts: [Front] = []
    /// Materials whose drawers are priced as solid wood, whatever the front.
    var solidDrawerMaterials: [String] = []
    /// Seed values for the cabinet model, keyed like the estimation table's rows.
    var cabinet: [String: Double] = [:]
    var pricing = Pricing()
    var request = Request()
    var seed = Seed()

    public init() {}

    public static let empty = EstimatePack()

    /// The pack at this file; a missing or unreadable file is logged and gives the empty pack.
    public static func load(_ url: URL?) -> EstimatePack {
        guard let url else { return .empty }
        do {
            return try JSONDecoder().decode(EstimatePack.self, from: Data(contentsOf: url))
        } catch {
            Log.failure("EstimatePackUnreadable", detail: url.lastPathComponent + ": " + String(describing: error))
            return .empty
        }
    }
}
