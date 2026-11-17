import Foundation

public struct DrawingSetup: Codable, Equatable, Sendable {
    public var name: String
    public var widths: [Int]
    public var materials: [MaterialOption]
    public var elevation: Elevation
    public var look: Look
    public var carcass: CarcassRules
    public var words: CabinetWords
    public var sheet: SheetTemplate
    public var fileName: String

    public init(name: String = "", widths: [Int] = [], materials: [MaterialOption] = [], elevation: Elevation = Elevation(),
                look: Look = Look(), carcass: CarcassRules = CarcassRules(), words: CabinetWords = CabinetWords(), sheet: SheetTemplate = SheetTemplate(), fileName: String = "") {
        self.name = name
        self.widths = widths
        self.materials = materials
        self.elevation = elevation
        self.look = look
        self.carcass = carcass
        self.words = words
        self.sheet = sheet
        self.fileName = fileName
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        widths = try values.decodeIfPresent([Int].self, forKey: .widths) ?? []
        materials = try values.decodeIfPresent([MaterialOption].self, forKey: .materials) ?? []
        elevation = try values.decodeIfPresent(Elevation.self, forKey: .elevation) ?? Elevation()
        look = try values.decodeIfPresent(Look.self, forKey: .look) ?? Look()
        carcass = try values.decodeIfPresent(CarcassRules.self, forKey: .carcass) ?? CarcassRules()
        words = try values.decodeIfPresent(CabinetWords.self, forKey: .words) ?? CabinetWords()
        sheet = try values.decodeIfPresent(SheetTemplate.self, forKey: .sheet) ?? SheetTemplate()
        fileName = try values.decodeIfPresent(String.self, forKey: .fileName) ?? ""
    }

    public static let empty = DrawingSetup()

    public func material(_ id: String?) -> MaterialOption? {
        guard let id else { return nil }
        return materials.first { $0.id == id } ?? MaterialOption(id: id, name: id)
    }
}

public struct Elevation: Codable, Equatable, Sendable {
    public var worktop: Int
    public var carcass: Int
    public var plinth: Int
    public var depth: Int

    public init(worktop: Int = 0, carcass: Int = 0, plinth: Int = 0, depth: Int = 0) {
        self.worktop = worktop
        self.carcass = carcass
        self.plinth = plinth
        self.depth = depth
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        worktop = try values.decodeIfPresent(Int.self, forKey: .worktop) ?? 0
        carcass = try values.decodeIfPresent(Int.self, forKey: .carcass) ?? 0
        plinth = try values.decodeIfPresent(Int.self, forKey: .plinth) ?? 0
        depth = try values.decodeIfPresent(Int.self, forKey: .depth) ?? 0
    }

    public var height: Int { worktop + carcass + plinth }
}

public struct Look: Codable, Equatable, Sendable {
    public var azimuth: Double
    public var tilt: Double

    public init(azimuth: Double = 0, tilt: Double = 0) {
        self.azimuth = azimuth
        self.tilt = tilt
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        azimuth = try values.decodeIfPresent(Double.self, forKey: .azimuth) ?? 0
        tilt = try values.decodeIfPresent(Double.self, forKey: .tilt) ?? 0
    }
}
