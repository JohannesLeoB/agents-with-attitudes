import Foundation

public struct DrawingSetup: Decodable, Equatable, Sendable {
    public var name: String
    public var widths: [Int]
    public var materials: [MaterialOption]
    public var look: Look
    public var words: CabinetWords
    public var sheet: SheetTemplate
    public var fileName: String
    public var sketch: SketchSetup
    public var board: BoardSetup
    public var compare = CompareSetup()

    public init(name: String = "", widths: [Int] = [], materials: [MaterialOption] = [],
                look: Look = Look(), words: CabinetWords = CabinetWords(), sheet: SheetTemplate = SheetTemplate(), fileName: String = "",
                sketch: SketchSetup = SketchSetup(), board: BoardSetup = BoardSetup()) {
        self.name = name
        self.widths = widths
        self.materials = materials
        self.look = look
        self.words = words
        self.sheet = sheet
        self.fileName = fileName
        self.sketch = sketch
        self.board = board
    }

    enum CodingKeys: String, CodingKey {
        case name, widths, materials, look, words, sheet, fileName, sketch, board, compare
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        widths = try values.decodeIfPresent([Int].self, forKey: .widths) ?? []
        materials = try values.decodeIfPresent([MaterialOption].self, forKey: .materials) ?? []
        look = try values.decodeIfPresent(Look.self, forKey: .look) ?? Look()
        words = try values.decodeIfPresent(CabinetWords.self, forKey: .words) ?? CabinetWords()
        sheet = try values.decodeIfPresent(SheetTemplate.self, forKey: .sheet) ?? SheetTemplate()
        fileName = try values.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        sketch = try values.decodeIfPresent(SketchSetup.self, forKey: .sketch) ?? SketchSetup()
        board = try values.decodeIfPresent(BoardSetup.self, forKey: .board) ?? BoardSetup()
        compare = try values.decodeIfPresent(CompareSetup.self, forKey: .compare) ?? CompareSetup()
    }

    public static let empty = DrawingSetup()

    public func material(_ id: String?) -> MaterialOption? {
        guard let id else { return nil }
        return materials.first { $0.id == id } ?? MaterialOption(id: id, name: id)
    }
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

public struct SketchSetup: Decodable, Equatable, Sendable {
    public var angleSteps: [Double]
    public var angleStep: Double
    public var lengthSteps: [Double]
    public var lengthStep: Double
    public var symbolSize: Double
    public var symbols: [SketchSymbol]
    /// Pen widths on screen in points to choose from, and the one a new drawing starts with.
    public var penWidths: [Double]
    public var penWidth: Double
    /// Share of the width a pen keeps at the lightest tablet pressure (0…1); 1 ignores pressure.
    public var penPressureFloor: Double

    public init(angleSteps: [Double] = [], angleStep: Double = 0, lengthSteps: [Double] = [], lengthStep: Double = 0, symbolSize: Double = 0,
                symbols: [SketchSymbol] = [], penWidths: [Double] = [], penWidth: Double = 1, penPressureFloor: Double = 1) {
        self.angleSteps = angleSteps
        self.angleStep = angleStep
        self.lengthSteps = lengthSteps
        self.lengthStep = lengthStep
        self.symbolSize = symbolSize
        self.symbols = symbols
        self.penWidths = penWidths
        self.penWidth = penWidth
        self.penPressureFloor = penPressureFloor
    }

    enum CodingKeys: String, CodingKey {
        case angleSteps, angleStep, lengthSteps, lengthStep, symbolSize, symbols, penWidths, penWidth, penPressureFloor
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        angleSteps = try values.decodeIfPresent([Double].self, forKey: .angleSteps) ?? []
        angleStep = try values.decodeIfPresent(Double.self, forKey: .angleStep) ?? 0
        lengthSteps = try values.decodeIfPresent([Double].self, forKey: .lengthSteps) ?? []
        lengthStep = try values.decodeIfPresent(Double.self, forKey: .lengthStep) ?? 0
        symbolSize = try values.decodeIfPresent(Double.self, forKey: .symbolSize) ?? 0
        symbols = try values.decodeIfPresent([SketchSymbol].self, forKey: .symbols) ?? []
        penWidths = try values.decodeIfPresent([Double].self, forKey: .penWidths) ?? []
        penWidth = try values.decodeIfPresent(Double.self, forKey: .penWidth) ?? penWidths.first ?? 1
        penPressureFloor = try values.decodeIfPresent(Double.self, forKey: .penPressureFloor) ?? 1
    }

    public func symbol(_ id: String) -> SketchSymbol? {
        symbols.first { $0.id == id }
    }

    public var groups: [String] {
        symbols.reduce(into: [String]()) { if !$0.contains($1.group) { $0.append($1.group) } }
    }
}

public struct SketchSymbol: Decodable, Equatable, Identifiable, Sendable {
    public enum Mount: String, Decodable, Sendable {
        case wall
        case free
    }

    public var id: String
    public var name: String
    public var group: String
    public var layer: String
    public var mount: Mount
    public var path: String
    public var height: Double?
    public var color: String?

    public init(id: String, name: String, group: String = "", layer: String = "", mount: Mount = .free, path: String, height: Double? = nil,
                color: String? = nil) {
        self.id = id
        self.name = name
        self.group = group
        self.layer = layer
        self.mount = mount
        self.path = path
        self.height = height
        self.color = color
    }

    enum CodingKeys: String, CodingKey {
        case id, name, group, layer, mount, path, height, color
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? id
        group = try values.decodeIfPresent(String.self, forKey: .group) ?? ""
        layer = try values.decodeIfPresent(String.self, forKey: .layer) ?? ""
        mount = (try? values.decodeIfPresent(Mount.self, forKey: .mount)) ?? .free
        path = try values.decodeIfPresent(String.self, forKey: .path) ?? ""
        height = try values.decodeIfPresent(Double.self, forKey: .height)
        color = try values.decodeIfPresent(String.self, forKey: .color)
    }
}
