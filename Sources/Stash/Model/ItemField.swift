import Foundation

public struct ItemField: @unchecked Sendable {
    public enum Kind {
        case position
        case quantity
        case text(ReferenceWritableKeyPath<Item, String>)
        case number(ReferenceWritableKeyPath<Item, Double?>)
    }

    public let column: String
    public let kind: Kind
    public let role: SourceRole?
    public let key: String?

    init(_ column: String, _ kind: Kind, role: SourceRole? = nil, key: String? = nil) {
        self.column = column
        self.kind = kind
        self.role = role
        self.key = key
    }

    public var numeric: Bool {
        if case .text = kind { return false }
        return true
    }

    public func text(of item: Item) -> String {
        switch kind {
        case .position: String(item.position)
        case .quantity: String(item.quantity)
        case .text(let path): item[keyPath: path]
        case .number(let path): NumberText.format(item[keyPath: path])
        }
    }

    public func copy(from probe: Item, to item: Item) {
        switch kind {
        case .position: break
        case .quantity: item.quantity = probe.quantity
        case .text(let path): item[keyPath: path] = probe[keyPath: path]
        case .number(let path): item[keyPath: path] = probe[keyPath: path]
        }
    }
}

extension Item {
    public static let fields: [ItemField] = [
        ItemField("Pos", .position),
        ItemField("Container", .text(\.container), role: .place, key: "container"),
        ItemField("Hauptkategorie", .text(\.mainCategory), role: .group, key: "category"),
        ItemField("Unterkategorie", .text(\.subcategory), role: .subgroup, key: "subcategory"),
        ItemField("Artikelbezeichnung", .text(\.name), role: .title, key: "name"),
        ItemField("Menge", .quantity, role: .quantity),
        ItemField("Menge_gesichert", .text(\.quantityConfirmed), role: .counted),
        ItemField("Bauform_Masse", .text(\.dimensionsNote), role: .dimensions, key: "dimensions_note"),
        ItemField("Elektrische_Parameter", .text(\.electricalParameters), role: .electrical, key: "electrical_parameters"),
        ItemField("Hersteller", .text(\.manufacturer), role: .maker, key: "manufacturer"),
        ItemField("Typ_Modell", .text(\.modelType), role: .model, key: "model"),
        ItemField("Hersteller_Artikelnr", .text(\.manufacturerNumber), role: .makerNumber, key: "manufacturer_number"),
        ItemField("EAN_Barcode", .text(\.ean), role: .barcode, key: "ean"),
        ItemField("Einheit", .text(\.unit), role: .unit, key: "unit"),
        ItemField("Breite_mm", .number(\.widthMM), role: .width, key: "width_mm"),
        ItemField("Hoehe_mm", .number(\.heightMM), role: .height, key: "height_mm"),
        ItemField("Tiefe_mm", .number(\.depthMM), role: .depth, key: "depth_mm"),
        ItemField("Laenge_mm", .number(\.lengthMM), role: .length, key: "length_mm"),
        ItemField("Spannung_V", .number(\.voltageV), role: .voltage, key: "voltage_v"),
        ItemField("Strom_A", .number(\.currentA), role: .current, key: "current_a"),
        ItemField("Rastermass_mm", .number(\.pitchMM), role: .pitch, key: "pitch_mm"),
        ItemField("Tags", .text(\.tags), role: .tags, key: "tags"),
        ItemField("Produktlink", .text(\.productLink), role: .link, key: "product_link"),
        ItemField("Datenblatt_Link", .text(\.datasheetLink), role: .datasheet, key: "datasheet_link"),
        ItemField("Zustand", .text(\.condition), role: .condition, key: "condition"),
        ItemField("Konfidenz", .text(\.confidence), role: .confidence),
        ItemField("Quelle_Foto", .text(\.photoSource), role: .photoSource),
        ItemField("SF_Symbol", .text(\.sfSymbol), role: .symbol),
        ItemField("Referenzlink", .text(\.referenceLink), role: .referenceLink, key: "reorder_link"),
        ItemField("Bilddatei", .text(\.imageFile)),
        ItemField("Material", .text(\.material), role: .material, key: "material"),
        ItemField("Farbe", .text(\.color), role: .color, key: "color"),
    ]

    public static func field(_ role: SourceRole) -> ItemField? {
        fields.first { $0.role == role }
    }
}
