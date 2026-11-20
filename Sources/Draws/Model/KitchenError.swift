import Foundation

public enum KitchenError: Error, Equatable, Sendable {
    case empty
    case turn(Int)
    case join(Int)
    case size(String, Measure)
    case host(String)
    case unknown(String, String)
    case noDrawers(String)
    case frontsTooTall(String, Double, Double)
    case noHeightLeft(String)
    case frontTooLow(String, Int, Double)
    case fit(String, String)
    case drawerFit(String)
    case overlap(String, String)
    case noDrawerSplit(Int)

    public enum Measure: String, Sendable {
        case width, height, depth, front
    }

    public var key: String {
        switch self {
        case .empty: "draws.kitchen.empty"
        case .turn: "draws.kitchen.turn"
        case .join: "draws.kitchen.join"
        case .size(_, let measure): "draws.kitchen.size." + measure.rawValue
        case .host: "draws.kitchen.host"
        case .unknown: "draws.kitchen.unknown"
        case .noDrawers: "draws.kitchen.noDrawers"
        case .frontsTooTall: "draws.kitchen.frontsTooTall"
        case .noHeightLeft: "draws.kitchen.noHeightLeft"
        case .frontTooLow: "draws.kitchen.frontTooLow"
        case .fit: "draws.kitchen.fit"
        case .drawerFit: "draws.kitchen.drawerFit"
        case .overlap: "draws.kitchen.overlap"
        case .noDrawerSplit: "draws.kitchen.noDrawerSplit"
        }
    }

    public var arguments: [String] {
        switch self {
        case .empty: []
        case .turn(let degrees): [String(degrees)]
        case .join(let run): [String(run + 1)]
        case .size(let id, _), .host(let id), .noDrawers(let id), .noHeightLeft(let id), .drawerFit(let id): [id]
        case .unknown(let id, let name), .fit(let id, let name): [id, name]
        case .frontsTooTall(let id, let fronts, let cabinet): [id, Self.millimetres(fronts), Self.millimetres(cabinet)]
        case .frontTooLow(let id, let index, let height): [id, String(index + 1), Self.millimetres(height)]
        case .overlap(let first, let second): [first, second]
        case .noDrawerSplit(let count): [String(count)]
        }
    }

    static func millimetres(_ value: Double) -> String { String(Int(value.rounded())) }
}
