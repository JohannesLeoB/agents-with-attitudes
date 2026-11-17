import Foundation

struct SignalStore {
    let url: URL

    func load() -> [String: DatasetSignal] {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String: DatasetSignal].self, from: $0) } ?? [:]
    }

    func save(_ signals: [String: DatasetSignal]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(signals) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
