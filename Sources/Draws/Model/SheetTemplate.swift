import Foundation

public struct SheetTemplate: Codable, Equatable, Sendable {
    public var name: String
    public var format: String
    public var width: Double
    public var height: Double
    public var margin: Double
    public var column: Double
    public var gap: Double
    public var logoHeight: Double
    public var scales: [Int]
    public var thin: Double
    public var thick: Double
    public var labelSize: Double
    public var textSize: Double
    public var titleSize: Double
    public var stampSize: Double
    public var dateFormat: String
    public var logo: String
    public var fields: [TitleField]

    public init(name: String = "", format: String = "", width: Double = 0, height: Double = 0, margin: Double = 0, column: Double = 0,
                gap: Double = 0, logoHeight: Double = 0, scales: [Int] = [], thin: Double = 0, thick: Double = 0, labelSize: Double = 0,
                textSize: Double = 0, titleSize: Double = 0, stampSize: Double = 0, dateFormat: String = "", logo: String = "",
                fields: [TitleField] = []) {
        self.name = name
        self.format = format
        self.width = width
        self.height = height
        self.margin = margin
        self.column = column
        self.gap = gap
        self.logoHeight = logoHeight
        self.scales = scales
        self.thin = thin
        self.thick = thick
        self.labelSize = labelSize
        self.textSize = textSize
        self.titleSize = titleSize
        self.stampSize = stampSize
        self.dateFormat = dateFormat
        self.logo = logo
        self.fields = fields
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        format = try values.decodeIfPresent(String.self, forKey: .format) ?? ""
        width = try values.decodeIfPresent(Double.self, forKey: .width) ?? 0
        height = try values.decodeIfPresent(Double.self, forKey: .height) ?? 0
        margin = try values.decodeIfPresent(Double.self, forKey: .margin) ?? 0
        column = try values.decodeIfPresent(Double.self, forKey: .column) ?? 0
        gap = try values.decodeIfPresent(Double.self, forKey: .gap) ?? 0
        logoHeight = try values.decodeIfPresent(Double.self, forKey: .logoHeight) ?? 0
        scales = try values.decodeIfPresent([Int].self, forKey: .scales) ?? []
        thin = try values.decodeIfPresent(Double.self, forKey: .thin) ?? 0
        thick = try values.decodeIfPresent(Double.self, forKey: .thick) ?? 0
        labelSize = try values.decodeIfPresent(Double.self, forKey: .labelSize) ?? 0
        textSize = try values.decodeIfPresent(Double.self, forKey: .textSize) ?? 0
        titleSize = try values.decodeIfPresent(Double.self, forKey: .titleSize) ?? 0
        stampSize = try values.decodeIfPresent(Double.self, forKey: .stampSize) ?? 0
        dateFormat = try values.decodeIfPresent(String.self, forKey: .dateFormat) ?? ""
        logo = try values.decodeIfPresent(String.self, forKey: .logo) ?? ""
        fields = try values.decodeIfPresent([TitleField].self, forKey: .fields) ?? []
    }

    public var drawingWidth: Double { width - margin * 2 - column - gap * 2 }

    public var drawingHeight: Double { height - margin * 2 - gap * 2 }

    public var drawable: Bool { width > 0 && height > 0 && drawingWidth > 0 && drawingHeight > 0 }
}

public struct TitleField: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let source: String
    public let text: String
    public let wide: Bool

    public init(id: String, label: String, source: String = "", text: String = "", wide: Bool = false) {
        self.id = id
        self.label = label
        self.source = source
        self.text = text
        self.wide = wide
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        source = try values.decodeIfPresent(String.self, forKey: .source) ?? ""
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? source
        label = try values.decodeIfPresent(String.self, forKey: .label) ?? ""
        text = try values.decodeIfPresent(String.self, forKey: .text) ?? ""
        wide = try values.decodeIfPresent(Bool.self, forKey: .wide) ?? false
    }
}
