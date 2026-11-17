import Foundation

public enum PackRuleEngine {
    public static func holds(_ rule: PackRule, for item: Item, image column: String? = nil) -> Bool {
        let read = { (term: PackTerm) in text(term, item: item, image: column) }
        switch rule {
        case .and(let left, let right):
            return holds(left, for: item, image: column) && holds(right, for: item, image: column)
        case .or(let left, let right):
            return holds(left, for: item, image: column) || holds(right, for: item, image: column)
        case .begins(let subject, let value):
            return read(subject).hasPrefix(read(value))
        case .contains(let subject, let value):
            let wanted = read(value)
            return wanted.isEmpty || read(subject).contains(wanted)
        case .notIn(let subject, let values):
            let value = read(subject)
            return !values.contains { compare(value, .equal, read($0), numeric: subject.isNumber || $0.isNumber) }
        case .compare(let left, let comparison, let right):
            return compare(read(left), comparison, read(right), numeric: left.isNumber || right.isNumber)
        }
    }

    public static func compare(_ left: String, _ comparison: PackComparison, _ right: String, numeric: Bool) -> Bool {
        switch comparison {
        case .equal, .unequal:
            let same: Bool
            if numeric {
                guard let one = number(left), let other = number(right) else { return comparison == .unequal }
                same = one == other
            } else {
                same = left == right
            }
            return comparison == .equal ? same : !same
        case .less, .lessOrEqual, .greater, .greaterOrEqual:
            guard let one = number(left), let other = number(right) else { return false }
            switch comparison {
            case .less: return one < other
            case .lessOrEqual: return one <= other
            case .greater: return one > other
            default: return one >= other
            }
        }
    }

    public static func number(_ text: String) -> Double? {
        NumberText.leading(text)?.value
    }

    public static func text(_ term: PackTerm, item: Item, image column: String?) -> String {
        switch term {
        case .text(let text): text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .number(let value): NumberText.format(value)
        case .field(let name): value(name, of: item, image: column).trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    public static func value(_ name: String, of item: Item, image column: String?) -> String {
        switch name.lowercased() {
        case "titel": return item.name
        case "menge": return String(item.quantity)
        case "menge_gesichert": return item.quantityConfirmed
        case "konfidenz": return item.confidence
        case "einheit": return item.unit
        case "gruppe": return item.mainCategory
        case "untergruppe": return item.subcategory
        case "ort": return item.container
        case "hersteller": return item.manufacturer
        case "modell": return item.modelType
        case "herstellernummer": return item.manufacturerNumber
        case "barcode": return item.ean
        case "produktlink": return item.productLink
        case "datenblatt": return item.datasheetLink
        case "referenzlink": return item.referenceLink
        case "quelle_foto": return item.photoSource
        case "symbol": return item.sfSymbol
        case "mindest": return String(item.minQuantity)
        case "tags": return item.tags
        case "zustand": return item.condition
        case "spannung": return NumberText.format(item.voltageV)
        case "strom": return NumberText.format(item.currentA)
        case "rastermass": return NumberText.format(item.pitchMM)
        case "breite": return NumberText.format(item.widthMM)
        case "hoehe": return NumberText.format(item.heightMM)
        case "tiefe": return NumberText.format(item.depthMM)
        case "laenge": return NumberText.format(item.lengthMM)
        case "elektrische": return item.electricalParameters
        case "masse": return item.dimensionsNote
        case "bild":
            if !item.imageFile.isEmpty { return item.imageFile }
            return column.flatMap { extra($0, of: item) } ?? ""
        case "bild_vorhanden": return item.imageFile.isEmpty ? "Nein" : "Ja"
        default: return extra(name, of: item) ?? ""
        }
    }

    public static func extra(_ name: String, of item: Item) -> String? {
        let fields = item.extraFields
        if let exact = fields[name] { return exact }
        let wanted = name.lowercased()
        return fields.first { $0.key.lowercased() == wanted }?.value
    }
}

extension PackTerm {
    public var isNumber: Bool {
        if case .number = self { return true }
        return false
    }
}
