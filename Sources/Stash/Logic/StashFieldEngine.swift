import Foundation

@MainActor
public enum StashFieldEngine {
    public static let texts: [String: ReferenceWritableKeyPath<Item, String>] = [
        "name": \.name, "container": \.container, "category": \.mainCategory, "subcategory": \.subcategory, "unit": \.unit,
        "manufacturer": \.manufacturer, "model": \.modelType, "manufacturer_number": \.manufacturerNumber, "ean": \.ean,
        "material": \.material, "color": \.color,
        "tags": \.tags, "product_link": \.productLink, "datasheet_link": \.datasheetLink, "reorder_link": \.referenceLink,
        "condition": \.condition, "dimensions_note": \.dimensionsNote, "electrical_parameters": \.electricalParameters,
    ]
    public static let counts: [String: ReferenceWritableKeyPath<Item, Int>] = [
        "minimum_quantity": \.minQuantity, "target_quantity": \.targetQuantity,
    ]
    public static let measures: [String: ReferenceWritableKeyPath<Item, Double?>] = [
        "voltage_v": \.voltageV, "current_a": \.currentA, "pitch_mm": \.pitchMM, "width_mm": \.widthMM, "height_mm": \.heightMM,
        "depth_mm": \.depthMM, "length_mm": \.lengthMM,
    ]
    nonisolated public static let quantity = "quantity"

    public static let roles: [String: SourceRole] = [
        "name": .title, "container": .place, "category": .group, "subcategory": .subgroup, "unit": .unit, "manufacturer": .maker,
        "model": .model, "manufacturer_number": .makerNumber, "ean": .barcode, "material": .material, "color": .color, "tags": .tags, "product_link": .link,
        "datasheet_link": .datasheet, "reorder_link": .referenceLink, "condition": .condition, "dimensions_note": .dimensions,
        "electrical_parameters": .electrical, "minimum_quantity": .minimum, "voltage_v": .voltage, "current_a": .current,
        "pitch_mm": .pitch, "width_mm": .width, "height_mm": .height, "depth_mm": .depth, "length_mm": .length,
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
            if counts[key] != nil {
                guard Int(value) != nil else { throw StashError("stash.error.fieldWhole", key) }
            } else if measures[key] != nil {
                guard value.isEmpty || Double(value.replacingOccurrences(of: ",", with: ".")) != nil else { throw StashError("stash.error.fieldNumber", key) }
            } else if texts[key] == nil, key != quantity {
                unknown.append(key)
            }
        }
        guard unknown.isEmpty else {
            let known = (Array(texts.keys) + Array(counts.keys) + Array(measures.keys)).sorted().joined(separator: ", ")
            throw StashError("stash.error.fieldsUnknown", unknown.sorted().joined(separator: ", "), known)
        }
        for (key, value) in fields {
            if let path = texts[key] {
                item[keyPath: path] = value
            } else if let path = counts[key], let number = Int(value) {
                item[keyPath: path] = number
            } else if let path = measures[key] {
                item[keyPath: path] = Double(value.replacingOccurrences(of: ",", with: "."))
            }
        }
    }
}
