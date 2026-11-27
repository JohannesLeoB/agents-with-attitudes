import Foundation

enum UnknownKeys {
    static func found(raw: Data, known: Data) -> Any? {
        guard let stored = try? JSONSerialization.jsonObject(with: raw), let read = try? JSONSerialization.jsonObject(with: known) else { return nil }
        return extra(stored, read)
    }

    static func extra(_ stored: Any, _ read: Any) -> Any? {
        if let stored = stored as? [String: Any], let read = read as? [String: Any] {
            var out: [String: Any] = [:]
            for (key, value) in stored {
                if let known = read[key] {
                    if let inner = extra(value, known) { out[key] = inner }
                } else {
                    out[key] = value
                }
            }
            return out.isEmpty ? nil : out
        }
        if let stored = stored as? [Any], let read = read as? [Any] {
            var out: [[String: Any]] = []
            for item in stored {
                guard let entry = item as? [String: Any], let id = entry[idKey] as? String, let match = Self.entry(id, in: read),
                      var inner = extra(entry, match) as? [String: Any] else { continue }
                inner[idKey] = id
                out.append(inner)
            }
            return out.isEmpty ? nil : out
        }
        return nil
    }

    static func adding(_ extra: Any, to value: Any) -> Any {
        if let extra = extra as? [String: Any], var value = value as? [String: Any] {
            for (key, kept) in extra {
                value[key] = value[key].map { adding(kept, to: $0) } ?? kept
            }
            return value
        }
        if let extra = extra as? [Any], let value = value as? [Any] {
            return value.map { item in
                guard let entry = item as? [String: Any], let id = entry[idKey] as? String, let kept = Self.entry(id, in: extra) else { return item }
                return adding(kept, to: entry)
            }
        }
        return value
    }

    static func data(_ encoded: Data, keeping extra: Any?) -> Data {
        guard let extra, let value = try? JSONSerialization.jsonObject(with: encoded) else { return encoded }
        return (try? JSONSerialization.data(withJSONObject: adding(extra, to: value), options: [.sortedKeys])) ?? encoded
    }

    private static let idKey = "id"

    private static func entry(_ id: String, in list: [Any]) -> [String: Any]? {
        list.lazy.compactMap { $0 as? [String: Any] }.first { $0[idKey] as? String == id }
    }
}
