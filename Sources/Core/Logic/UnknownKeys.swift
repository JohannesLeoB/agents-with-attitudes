import Foundation

public struct UnknownKeys: @unchecked Sendable {
    indirect enum Node {
        case whole(Any)
        case fields([String: Node])
        case list(ids: [String: Node], places: [Int: Node], count: Int)
        case changed(stored: String, read: String)
    }

    let root: Node

    public static func found(raw: Data, known: Data) -> UnknownKeys? {
        guard let stored = try? JSONSerialization.jsonObject(with: raw, options: .fragmentsAllowed),
              let read = try? JSONSerialization.jsonObject(with: known, options: .fragmentsAllowed) else { return nil }
        return found(stored: stored, read: read)
    }

    public static func found(stored: Any, read: Any) -> UnknownKeys? {
        node(stored, read).map(UnknownKeys.init)
    }

    public func data(_ encoded: Data) -> Data {
        guard let value = try? JSONSerialization.jsonObject(with: encoded, options: .fragmentsAllowed) else { return encoded }
        return (try? JSONSerialization.data(withJSONObject: object(value), options: [.sortedKeys, .fragmentsAllowed])) ?? encoded
    }

    public func object(_ value: Any) -> Any {
        Self.adding(root, to: value)
    }

    static func node(_ stored: Any, _ read: Any) -> Node? {
        if let stored = stored as? [String: Any], let read = read as? [String: Any] {
            var out: [String: Node] = [:]
            for (key, value) in stored {
                if let known = read[key] {
                    if let inner = node(value, known) { out[key] = inner }
                } else {
                    out[key] = .whole(value)
                }
            }
            return out.isEmpty ? nil : .fields(out)
        }
        if let stored = stored as? [Any], let read = read as? [Any] {
            var ids: [String: Node] = [:]
            var places: [Int: Node] = [:]
            for (index, item) in stored.enumerated() {
                if let id = identity(item) {
                    if let match = read.first(where: { identity($0) == id }), let inner = node(item, match) { ids[id] = inner }
                } else if stored.count == read.count, let inner = node(item, read[index]) {
                    places[index] = inner
                }
            }
            return ids.isEmpty && places.isEmpty ? nil : .list(ids: ids, places: places, count: stored.count)
        }
        if let stored = stored as? String, let read = read as? String, stored != read {
            return .changed(stored: stored, read: read)
        }
        return nil
    }

    static func adding(_ node: Node, to value: Any) -> Any {
        switch node {
        case .whole:
            return value
        case .changed(let stored, let read):
            return value as? String == read ? stored : value
        case .fields(let fields):
            guard var object = value as? [String: Any] else { return value }
            for (key, inner) in fields {
                if let current = object[key] {
                    object[key] = adding(inner, to: current)
                } else if case .whole(let kept) = inner {
                    object[key] = kept
                }
            }
            return object
        case .list(let ids, let places, let count):
            guard let list = value as? [Any] else { return value }
            return list.enumerated().map { index, item in
                if let id = identity(item) { return ids[id].map { adding($0, to: item) } ?? item }
                guard list.count == count, let inner = places[index] else { return item }
                return adding(inner, to: item)
            }
        }
    }

    private static let idKey = "id"

    private static func identity(_ item: Any) -> String? {
        (item as? [String: Any])?[idKey] as? String
    }
}
