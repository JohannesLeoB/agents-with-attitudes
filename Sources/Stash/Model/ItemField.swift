import Core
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
    public let pack: String?

    init(_ column: String, _ kind: Kind, role: SourceRole? = nil, key: String? = nil, pack: String? = nil) {
        self.column = column
        self.kind = kind
        self.role = role
        self.key = key
        self.pack = pack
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
        ItemField("Container", .text(\.container), role: .place, key: "container", pack: "ort"),
        ItemField("Hauptkategorie", .text(\.mainCategory), role: .group, key: "category", pack: "gruppe"),
        ItemField("Unterkategorie", .text(\.subcategory), role: .subgroup, key: "subcategory", pack: "untergruppe"),
        ItemField("Artikelbezeichnung", .text(\.name), role: .title, key: "name", pack: "titel"),
        ItemField("Menge", .quantity, role: .quantity),
        ItemField("Menge_gesichert", .text(\.quantityConfirmed), role: .counted, pack: "menge_gesichert"),
        ItemField("Bauform_Masse", .text(\.dimensionsNote), role: .dimensions, key: "dimensions_note", pack: "masse"),
        ItemField("Elektrische_Parameter", .text(\.electricalParameters), role: .electrical, key: "electrical_parameters", pack: "elektrische"),
        ItemField("Hersteller", .text(\.manufacturer), role: .maker, key: "manufacturer", pack: "hersteller"),
        ItemField("Typ_Modell", .text(\.modelType), role: .model, key: "model", pack: "modell"),
        ItemField("Hersteller_Artikelnr", .text(\.manufacturerNumber), role: .makerNumber, key: "manufacturer_number", pack: "herstellernummer"),
        ItemField("EAN_Barcode", .text(\.ean), role: .barcode, key: "ean", pack: "barcode"),
        ItemField("Einheit", .text(\.unit), role: .unit, key: "unit", pack: "einheit"),
        ItemField("Breite_mm", .number(\.widthMM), role: .width, key: "width_mm", pack: "breite"),
        ItemField("Hoehe_mm", .number(\.heightMM), role: .height, key: "height_mm", pack: "hoehe"),
        ItemField("Tiefe_mm", .number(\.depthMM), role: .depth, key: "depth_mm", pack: "tiefe"),
        ItemField("Laenge_mm", .number(\.lengthMM), role: .length, key: "length_mm", pack: "laenge"),
        ItemField("Spannung_V", .number(\.voltageV), role: .voltage, key: "voltage_v", pack: "spannung"),
        ItemField("Strom_A", .number(\.currentA), role: .current, key: "current_a", pack: "strom"),
        ItemField("Rastermass_mm", .number(\.pitchMM), role: .pitch, key: "pitch_mm", pack: "rastermass"),
        ItemField("Tags", .text(\.tags), role: .tags, key: "tags", pack: "tags"),
        ItemField("Produktlink", .text(\.productLink), role: .link, key: "product_link", pack: "produktlink"),
        ItemField("Datenblatt_Link", .text(\.datasheetLink), role: .datasheet, key: "datasheet_link", pack: "datenblatt"),
        ItemField("Zustand", .text(\.condition), role: .condition, key: "condition", pack: "zustand"),
        ItemField("Konfidenz", .text(\.confidence), role: .confidence, pack: "konfidenz"),
        ItemField("Quelle_Foto", .text(\.photoSource), role: .photoSource, pack: "quelle_foto"),
        ItemField("SF_Symbol", .text(\.sfSymbol), role: .symbol, pack: "symbol"),
        ItemField("Referenzlink", .text(\.referenceLink), role: .referenceLink, key: "reorder_link", pack: "referenzlink"),
        ItemField("Bilddatei", .text(\.imageFile)),
        ItemField("Material", .text(\.material), role: .material, key: "material", pack: "material"),
        ItemField("Farbe", .text(\.color), role: .color, key: "color", pack: "farbe"),
    ]

    public static func field(_ role: SourceRole) -> ItemField? {
        fields.first { $0.role == role }
    }

    public static func field(pack word: String) -> ItemField? {
        fields.first { $0.pack == word }
    }

    static func table<Value>(_ pairs: [(String, Value)]) -> [String: Value] {
        Dictionary(pairs) { first, _ in
            Log.failure("ItemFieldTwice", detail: String(describing: pairs.map(\.0)))
            return first
        }
    }
}
