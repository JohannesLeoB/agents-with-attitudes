import Foundation

@MainActor
public enum StashFieldEngine {
    public static let texts: [String: ReferenceWritableKeyPath<Item, String>] = [
        "name": \.name, "bezeichnung": \.name, "container": \.container, "kategorie": \.mainCategory,
        "hauptkategorie": \.mainCategory, "unterkategorie": \.subcategory, "einheit": \.unit, "hersteller": \.manufacturer,
        "typ": \.modelType, "herstellernummer": \.manufacturerNumber, "ean": \.ean, "tags": \.tags, "produktlink": \.productLink,
        "datenblatt": \.datasheetLink, "nachbestelllink": \.referenceLink, "zustand": \.condition, "bauform": \.dimensionsNote,
        "parameter": \.electricalParameters,
    ]
    public static let counts: [String: ReferenceWritableKeyPath<Item, Int>] = [
        "mindestbestand": \.minQuantity, "sollbestand": \.targetQuantity,
    ]
    public static let measures: [String: ReferenceWritableKeyPath<Item, Double?>] = [
        "spannung": \.voltageV, "strom": \.currentA, "raster": \.pitchMM, "breite": \.widthMM, "hoehe": \.heightMM,
        "tiefe": \.depthMM, "laenge": \.lengthMM,
    ]

    public static let roles: [String: SourceRole] = [
        "name": .title, "bezeichnung": .title, "container": .place, "kategorie": .group, "hauptkategorie": .group,
        "unterkategorie": .subgroup, "einheit": .unit, "hersteller": .maker, "typ": .model, "herstellernummer": .makerNumber,
        "ean": .barcode, "tags": .tags, "produktlink": .link, "datenblatt": .datasheet, "nachbestelllink": .referenceLink,
        "zustand": .condition, "bauform": .dimensions, "parameter": .electrical, "mindestbestand": .minimum,
        "spannung": .voltage, "strom": .current, "raster": .pitch, "breite": .width, "hoehe": .height, "tiefe": .depth,
        "laenge": .length,
    ]

    public static func read(_ key: String, of item: Item) -> String? {
        if let path = texts[key] { return item[keyPath: path] }
        if let path = counts[key] { return String(item[keyPath: path]) }
        if let path = measures[key] { return NumberText.format(item[keyPath: path]) }
        return nil
    }

    public static func write(_ fields: [String: String], to item: Item) throws {
        var unknown: [String] = []
        for (key, value) in fields {
            if let path = texts[key] {
                item[keyPath: path] = value
            } else if let path = counts[key] {
                guard let number = Int(value) else { throw StashError.invalid("\(key) braucht eine ganze Zahl.") }
                item[keyPath: path] = number
            } else if let path = measures[key] {
                let number = Double(value.replacingOccurrences(of: ",", with: "."))
                guard value.isEmpty || number != nil else { throw StashError.invalid("\(key) braucht eine Zahl.") }
                item[keyPath: path] = number
            } else if key != "menge" {
                unknown.append(key)
            }
        }
        guard unknown.isEmpty else {
            let known = (Array(texts.keys) + Array(counts.keys) + Array(measures.keys)).sorted().joined(separator: ", ")
            throw StashError.invalid("Unbekannte Felder: \(unknown.sorted().joined(separator: ", ")). Möglich: \(known).")
        }
    }
}
