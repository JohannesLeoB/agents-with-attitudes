import Foundation

enum KeptFile {
    enum Reading<Value> {
        case missing
        case read(Value)
        case unreadable
    }

    static let asideExtension = "unreadable"

    static func read<Value: Decodable>(_ type: Value.Type, at url: URL) -> Reading<Value> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        guard let data = try? Data(contentsOf: url), let value = try? JSONDecoder().decode(type, from: data) else { return .unreadable }
        return .read(value)
    }

    static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    @discardableResult
    static func setAside(_ url: URL) -> URL? {
        var target = url.appendingPathExtension(asideExtension)
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = url.appendingPathExtension(String(number)).appendingPathExtension(asideExtension)
            number += 1
        }
        return (try? FileManager.default.moveItem(at: url, to: target)) != nil ? target : nil
    }
}

extension DrawsState {
    func readKept<Value: Decodable>(_ type: Value.Type, at url: URL?, shared: Bool = false) -> Value? {
        guard let url else { return nil }
        switch KeptFile.read(type, at: url) {
        case .read(let value):
            return value
        case .missing:
            return nil
        case .unreadable:
            if shared || KeptFile.setAside(url) == nil {
                blockedFiles.insert(url.standardizedFileURL)
                failure = .plan(Self.blockedKey)
            } else {
                failure = .plan(Self.setAsideKey)
            }
            return nil
        }
    }

    @discardableResult
    func writeKept<Value: Encodable>(_ value: Value, to url: URL?, encoder: JSONEncoder = JSONEncoder(), failing key: String) -> Bool {
        guard let url else { return false }
        guard !blockedFiles.contains(url.standardizedFileURL), let data = try? encoder.encode(value) else {
            failure = .plan(key)
            return false
        }
        do {
            try KeptFile.write(data, to: url)
            return true
        } catch {
            failure = .plan(key)
            return false
        }
    }

    static let setAsideKey = "draws.failure.setAside"
    static let blockedKey = "draws.failure.blocked"
    static let unkeptKey = "draws.failure.unkept"
}
