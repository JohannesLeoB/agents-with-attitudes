import Foundation

public enum SourceRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case title, number, quantity, unit, group, subgroup, place, maker, model, makerNumber, barcode
    case photoSource, symbol, referenceLink
    case link, datasheet, image, minimum, tags, condition, confidence, counted
    case voltage, current, pitch, width, height, depth, length, electrical, dimensions
    case extra, skip

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .title: "Titel"
        case .number: "Nummer"
        case .quantity: "Menge"
        case .unit: "Einheit"
        case .group: "Gruppe"
        case .subgroup: "Untergruppe"
        case .place: "Ort, Container"
        case .maker: "Hersteller"
        case .model: "Typ, Modell"
        case .makerNumber: "Herstellernummer"
        case .barcode: "Barcode"
        case .photoSource: "Quelle Foto"
        case .symbol: "SF-Symbol"
        case .referenceLink: "Referenzlink"
        case .link: "Link"
        case .datasheet: "Datenblatt"
        case .image: "Bild"
        case .minimum: "Mindestbestand"
        case .tags: "Tags"
        case .condition: "Zustand"
        case .confidence: "Konfidenz"
        case .counted: "Menge gesichert"
        case .voltage: "Spannung (V)"
        case .current: "Strom (A)"
        case .pitch: "Rastermaß (mm)"
        case .width: "Breite (mm)"
        case .height: "Höhe (mm)"
        case .depth: "Tiefe (mm)"
        case .length: "Länge (mm)"
        case .electrical: "Elektrische Angaben"
        case .dimensions: "Maße, Bauform"
        case .extra: "Weiteres Feld"
        case .skip: "Weglassen"
        }
    }

    var once: Bool { self != .extra && self != .skip }
}

public enum SourceCertainty: Int, Codable, Sendable, Comparable {
    case guess = 1, likely = 2, sure = 3

    public static func < (lhs: SourceCertainty, rhs: SourceCertainty) -> Bool { lhs.rawValue < rhs.rawValue }
}

public struct SourceColumn: Identifiable, Equatable, Codable, Sendable {
    public var name: String
    public var role: SourceRole
    public var certainty: SourceCertainty
    public let samples: [String]
    public var key: String?

    public init(name: String, role: SourceRole, certainty: SourceCertainty, samples: [String], key: String? = nil) {
        self.name = name
        self.role = role
        self.certainty = certainty
        self.samples = samples
        self.key = key
    }

    public var id: String { name }
}

public struct SourceMapping: Equatable, Codable, Sendable {
    public var source: String
    public var table: String
    public var columns: [SourceColumn]
    public var pack: String?

    public func column(for role: SourceRole) -> String? { columns.first { $0.role == role }?.name }
}
