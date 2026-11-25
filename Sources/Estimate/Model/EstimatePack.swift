import Core
import Foundation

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
        var worktopCategories: [String] = []
        var entries: [LexiconEntry] = []
    }

    public struct Stage: Codable, Sendable {
        let label: String
        let ratePerHour: Decimal
        let minutesPerCabinet: Double
    }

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
        let thin: Bool
        let solidDrawers: Bool
        let signals: [String]
    }

    public struct Pricing: Codable, Sendable {
        public struct MaterialRule: Codable, Sendable {
            let material: String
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
        var densityBands: [Double] = []
        var anchorClasses: [AnchorClass] = []
        var sumWords: [String] = []
        var frontMaterials: [String] = []
    }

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
    var solidDrawerMaterials: [String] = []
    var cabinet: [String: Double] = [:]
    var pricing = Pricing()
    var request = Request()
    var seed = Seed()

    public init() {}

    public static let empty = EstimatePack()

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
