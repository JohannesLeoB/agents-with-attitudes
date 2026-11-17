import Foundation

enum SetupLayerEngine {
    static let separator: Character = "."

    static func layers(_ data: Data) -> [[String: Any]] {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return [] }
        if let list = object as? [[String: Any]] { return list }
        if let single = object as? [String: Any] { return single["level"] == nil ? [] : [single] }
        return []
    }

    static func apply(_ layers: [[String: Any]], to kitchen: [String: Any]) -> (kitchen: [String: Any], values: [String: SetupValue]) {
        var kitchen = kitchen
        var values: [String: SetupValue] = [:]
        let ordered = layers.enumerated().compactMap { index, layer -> (Int, Int, [String: Any])? in
            guard let level = (layer["level"] as? String).flatMap(SetupLevel.init(rawValue:)) else { return nil }
            return (level.rank, index, layer)
        }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }
        for (_, _, layer) in ordered {
            guard let level = (layer["level"] as? String).flatMap(SetupLevel.init(rawValue:)),
                  let entries = layer["values"] as? [String: Any] else { continue }
            let name = (layer["label"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? layer["id"] as? String ?? ""
            for path in entries.keys.sorted() {
                guard let entry = entries[path] as? [String: Any],
                      let status = (entry["status"] as? String).flatMap(SetupStatus.init(rawValue:)) else { continue }
                let given = entry["value"].flatMap { $0 is NSNull ? nil : $0 }
                if let given { kitchen = put(given, at: path.split(separator: separator).map(String.init), in: kitchen) }
                let shown = given.map(text) ?? values[path]?.value ?? read(path, in: kitchen).map(text) ?? ""
                let note = [entry["atom"] as? String, entry["note"] as? String].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                values[path] = SetupValue(path: path, value: shown, level: level, status: status, evidence: entry["evidence"] as? String ?? "",
                                          note: note, layer: name)
            }
        }
        return (kitchen, values)
    }

    static func put(_ value: Any, at keys: [String], in object: [String: Any]) -> [String: Any] {
        guard let first = keys.first else { return object }
        var object = object
        if keys.count == 1 {
            object[first] = value
        } else {
            object[first] = put(value, at: Array(keys.dropFirst()), in: object[first] as? [String: Any] ?? [:])
        }
        return object
    }

    static func read(_ path: String, in object: [String: Any]) -> Any? {
        var current: Any? = object
        for key in path.split(separator: separator) {
            current = (current as? [String: Any])?[String(key)]
        }
        return current
    }

    static func text(_ value: Any) -> String {
        if let number = value as? NSNumber { return number.stringValue }
        if let string = value as? String { return string }
        if let list = value as? [Any] { return list.map(text).joined(separator: ", ") }
        return ""
    }
}
