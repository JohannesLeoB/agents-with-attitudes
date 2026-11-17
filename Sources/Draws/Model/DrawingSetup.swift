import Foundation

public struct DrawingSetup: Codable, Equatable, Sendable {
    public var name: String
    public var widths: [Int]
    public var materials: [MaterialOption]
    public var elevation: Elevation
    public var sheet: SheetTemplate
    public var fileName: String

    public init(name: String = "", widths: [Int] = [], materials: [MaterialOption] = [], elevation: Elevation = Elevation(),
                sheet: SheetTemplate = SheetTemplate(), fileName: String = "") {
        self.name = name
        self.widths = widths
        self.materials = materials
        self.elevation = elevation
        self.sheet = sheet
        self.fileName = fileName
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        widths = try values.decodeIfPresent([Int].self, forKey: .widths) ?? []
        materials = try values.decodeIfPresent([MaterialOption].self, forKey: .materials) ?? []
        elevation = try values.decodeIfPresent(Elevation.self, forKey: .elevation) ?? Elevation()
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

    public init(worktop: Int = 0, carcass: Int = 0, plinth: Int = 0) {
        self.worktop = worktop
        self.carcass = carcass
        self.plinth = plinth
    }

    public var height: Int { worktop + carcass + plinth }
}
