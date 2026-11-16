import Foundation

@MainActor
enum StashFieldEngine {
    static let texts: [String: ReferenceWritableKeyPath<Item, String>] = [
        "name": \.name, "bezeichnung": \.name, "container": \.container, "kategorie": \.mainCategory,
        "hauptkategorie": \.mainCategory, "unterkategorie": \.subcategory, "einheit": \.unit, "hersteller": \.manufacturer,
        "typ": \.modelType, "herstellernummer": \.manufacturerNumber, "ean": \.ean, "tags": \.tags, "produktlink": \.productLink,
        "datenblatt": \.datasheetLink, "nachbestelllink": \.referenceLink, "zustand": \.condition, "bauform": \.dimensionsNote,
        "parameter": \.electricalParameters,
    ]
    static let counts: [String: ReferenceWritableKeyPath<Item, Int>] = [
        "mindestbestand": \.minQuantity, "sollbestand": \.targetQuantity,
    ]
    static let measures: [String: ReferenceWritableKeyPath<Item, Double?>] = [
        "spannung": \.voltageV, "strom": \.currentA, "raster": \.pitchMM, "breite": \.widthMM, "hoehe": \.heightMM,
        "tiefe": \.depthMM, "laenge": \.lengthMM,
    ]

    static func write(_ fields: [String: String], to item: Item) throws {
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
