import Foundation

enum KeptFileStore {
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
