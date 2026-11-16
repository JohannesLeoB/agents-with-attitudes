import Foundation

struct SignalStore {
    let url: URL

    func load() -> [String: DatasetSignal] {
        guard let data = try? Data(contentsOf: url), let entries = Self.entries(data) else { return [:] }
        return entries.compactMapValues { $0 }
    }

    func save(_ signals: [String: DatasetSignal]) {
        guard BackupStore.protect(url, intact: { Self.entries($0)?.values.allSatisfy { $0 != nil } ?? false }) else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(signals) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    static func entries(_ data: Data) -> [String: DatasetSignal?]? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return object.mapValues { value in
            guard JSONSerialization.isValidJSONObject(value), let one = try? JSONSerialization.data(withJSONObject: value) else { return nil }
            return try? JSONDecoder().decode(DatasetSignal.self, from: one)
        }
    }
}
