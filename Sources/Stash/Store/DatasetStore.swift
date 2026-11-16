import Foundation

struct DatasetStore {
    let url: URL

    static var live: DatasetStore { DatasetStore(url: AppPaths.supportDir.appendingPathComponent("datasets.json")) }

    func load() -> [StashDataset] {
        let saved = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([StashDataset].self, from: $0) } ?? []
        let rest = saved.filter { $0.id != StashDataset.first.id && $0.store != StashDataset.first.store }
        let named = saved.first { $0.id == StashDataset.first.id }
        let first = StashDataset(id: StashDataset.first.id, name: named?.name ?? StashDataset.first.name,
                                 mark: named?.mark ?? StashDataset.first.mark, store: StashDataset.first.store)
        return [first] + rest
    }

    func save(_ datasets: [StashDataset]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(datasets) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func next(name: String, existing: [StashDataset]) -> StashDataset {
        let id = UUID().uuidString.prefix(8).lowercased()
        return StashDataset(id: String(id), name: name, mark: StashDataset.mark(of: name), store: "Datensatz-\(id).store")
    }

    static func shelve(_ dataset: StashDataset, in root: URL = AppPaths.supportDir) {
        let shelf = root.appendingPathComponent("Entfernt", isDirectory: true)
            .appendingPathComponent(dataset.id + "-" + String(Int(Date().timeIntervalSince1970)), isDirectory: true)
        try? FileManager.default.createDirectory(at: shelf, withIntermediateDirectories: true)
        let names = [dataset.store, dataset.store + "-shm", dataset.store + "-wal", dataset.images, dataset.attachments]
        for name in names {
            let source = root.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            try? FileManager.default.moveItem(at: source, to: shelf.appendingPathComponent(name))
        }
    }

    static func freeName(_ base: String, existing: [StashDataset]) -> String {
        let names = Set(existing.map(\.name))
        var number = existing.count + 1
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }
}
