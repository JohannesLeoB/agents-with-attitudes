import Foundation

@MainActor
public enum StashFieldEngine {
    public static let texts: [String: ReferenceWritableKeyPath<Item, String>] = Dictionary(uniqueKeysWithValues: Item.fields.compactMap { field in
        if case .text(let path) = field.kind, let key = field.key { (key, path) } else { nil }
    })
    public static let counts: [String: ReferenceWritableKeyPath<Item, Int>] = [
        "minimum_quantity": \.minQuantity, "target_quantity": \.targetQuantity,
    ]
    public static let measures: [String: ReferenceWritableKeyPath<Item, Double?>] = Dictionary(uniqueKeysWithValues: Item.fields.compactMap { field in
        if case .number(let path) = field.kind, let key = field.key { (key, path) } else { nil }
    })
    nonisolated public static let quantity = "quantity"

    public static let roles: [String: SourceRole] = Dictionary(uniqueKeysWithValues: Item.fields.compactMap { field in
        field.key.flatMap { key in field.role.map { (key, $0) } }
    }).merging(["minimum_quantity": .minimum]) { current, _ in current }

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
