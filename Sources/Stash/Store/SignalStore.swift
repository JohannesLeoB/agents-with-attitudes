import Foundation

public struct SignalStore {
    public let url: URL

    public func load() throws -> [String: DatasetSignal] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        return try JSONDecoder().decode([String: DatasetSignal].self, from: Data(contentsOf: url))
    }

    public func save(_ signals: [String: DatasetSignal]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(signals)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
