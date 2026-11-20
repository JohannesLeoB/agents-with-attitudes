import Foundation

public enum Split: Hashable, Sendable {
    case door, pair, drawers(Int), drawerDoor, appliance(Appliance), open, glass

    public static let presets: [Split] = [.door, .pair, .drawers(2), .drawers(3), .drawers(4), .drawerDoor,
                                          .appliance(.dishwasher), .open, .glass]

    public var name: String {
        switch self {
        case .door: "door"
        case .pair: "pair"
        case .drawers(let n): "drawers\(n)"
        case .drawerDoor: "drawerdoor"
        case .appliance(let a): a.rawValue
        case .open: "open"
        case .glass: "glass"
        }
    }

    public init?(name: String) {
        let key = name.lowercased()
        if let found = Self.presets.first(where: { $0.name == key }) { self = found; return }
        if key.hasPrefix("drawers"), let n = Int(key.dropFirst(7)) { self = .drawers(n); return }
        if let a = Appliance(rawValue: key) { self = .appliance(a); return }
        return nil
    }

    func fronts(_ pack: KitchenSetup) throws -> [Front] {
        switch self {
        case .door: return [Front(type: .door, side: pack.door.side)]
        case .pair: return [Front(type: .door, side: .pair)]
        case .drawers(let n):
            guard pack.drawer.counts[String(n)] != nil else { throw KitchenError.edit("split", "no drawer split for \(n)") }
            return [Front(type: .drawers, count: n)]
        case .drawerDoor: return [Front(type: .drawers, count: 1, height: 2 * pack.drawer.min), Front(type: .door)]
        case .appliance(let a): return [Front(type: .appliance, appliance: a)]
        case .open: return [Front(type: .open)]
        case .glass: return [Front(type: .glass)]
        }
    }
}
