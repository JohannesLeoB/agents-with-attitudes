import Foundation

public struct KitchenSetup: Codable, Sendable, Equatable {
    public struct Heights: Codable, Sendable, Equatable {
        public var plinth: Double, cabinet: Double, worktop: Double

        enum CodingKeys: String, CodingKey {
            case plinth, worktop
            case cabinet = "carcass"
        }
    }
    public struct FrontSetup: Codable, Sendable, Equatable { public var thickness: Double, edge: Double, gap: Double }
    public struct DoorSetup: Codable, Sendable, Equatable {
        public var pairFrom: Double, angle: Double, flap: Double, side: HingeSide
    }
    public struct DrawerSetup: Codable, Sendable, Equatable {
        public var split: [String: Double], counts: [String: [String]], min: Double, reserve: Double
    }
    public struct KindSetup: Codable, Sendable, Equatable {
        public var mount: CabinetMount
        public var worktop: Bool?
        public var carries: Bool?
        public var width: Double, height: Double, depth: Double
        public var name: String
        public var front: String
        public var cornerDepths: [String: Double]?
    }
    public struct StartSetup: Codable, Sendable, Equatable {
        public var grip: GripStyle, style: FrontStyle, plinth: PlinthStyle, edge: Bool
        public var handleLength: Double, handleWidth: Double, handleReach: Double, handleInset: Double
        public var channel: Double, rail: Double, railReach: Double, leg: Double, legInset: Double, edgeWidth: Double
        public static let standard = StartSetup(grip: .push, style: .flat, plinth: .panel, edge: false, handleLength: 128,
                                               handleWidth: 12, handleReach: 20, handleInset: 40, channel: 20, rail: 50,
                                               railReach: 4, leg: 40, legInset: 30, edgeWidth: 4)
    }
    public struct Inlay: Codable, Sendable, Equatable { public var w: Double, d: Double, h: Double, fromFront: Double }
    public struct ApplianceSetup: Codable, Sendable, Equatable {
        public var name: String, material: String, height: Double, motion: String
        public var inlay: Inlay?
    }

    public var heights: Heights
    public var front: FrontSetup
    public var panel: Double
    public var back: Double
    public var shelf: Double
    public var overhang: Double
    public var wallGap: Double
    public var plinthSetback: Double
    public var door: DoorSetup
    public var drawer: DrawerSetup
    public var kinds: [String: KindSetup]
    public var appliance: [String: ApplianceSetup]
    public var materials: [String: String]
    public var words: [String: String]
    public var roles: [String: String]
    public var groups: [String: String]
    public var tints: [String: String]
    public var start: StartSetup?

    public static func decode(_ data: Data) throws -> KitchenSetup { try JSONDecoder().decode(KitchenSetup.self, from: data) }

    public static func load(_ url: URL) throws -> KitchenSetup { try decode(Data(contentsOf: url)) }
}
