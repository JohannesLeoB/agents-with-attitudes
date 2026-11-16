import Foundation

struct DatasetStore {
    let url: URL
    let first: StashDataset

    init(url: URL, first: StashDataset = .first) {
        self.url = url
        self.first = first
    }

    static func live(_ space: StashSpace) -> DatasetStore { DatasetStore(url: space.datasetsFile, first: space.first) }

    func load() -> [StashDataset] {
        let saved = ((try? Data(contentsOf: url)).flatMap(entries) ?? []).compactMap { $0 }
        let rest = saved.filter { $0.id != first.id && $0.store != first.store }
        let anchor = saved.first { $0.id == first.id } ?? first
        return [anchor] + rest
    }

    func save(_ datasets: [StashDataset]) {
        guard BackupStore.protect(url, intact: { entries($0)?.allSatisfy { $0 != nil } ?? false }) else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(datasets) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func entries(_ data: Data) -> [StashDataset?]? {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return nil }
        return list.map { element in
            guard var fields = element as? [String: Any] else { return nil }
            if fields["id"] as? String == first.id {
                fields["store"] = first.store
            }
            guard let one = try? JSONSerialization.data(withJSONObject: fields) else { return nil }
            return try? JSONDecoder().decode(StashDataset.self, from: one)
        }
    }

    static func next(name: String, existing: [StashDataset]) -> StashDataset {
        let id = UUID().uuidString.prefix(8).lowercased()
        return StashDataset(id: String(id), name: name, mark: StashDataset.mark(of: name), store: "Datensatz-\(id).store")
    }

    static func shelve(_ dataset: StashDataset, in root: URL = AppPaths.supportDir) {
        let shelf = root.appendingPathComponent("Entfernt", isDirectory: true)
            .appendingPathComponent(dataset.id + "-" + String(Int(Date().timeIntervalSince1970)), isDirectory: true)
        let folders = StashSpace.folders(for: dataset, in: root)
        let stores = [dataset.store, dataset.store + "-shm", dataset.store + "-wal"].map { root.appendingPathComponent($0) }
        let sources = stores + [folders.images, folders.attachments, folders.profile, StashSpace.sync(for: dataset, in: root)]
        let base = root.standardizedFileURL.path + "/"
        for source in sources where FileManager.default.fileExists(atPath: source.path) {
            let relative = String(source.standardizedFileURL.path.dropFirst(base.count))
            let target = shelf.appendingPathComponent(relative)
            try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? FileManager.default.moveItem(at: source, to: target)
        }
    }

    static func freeName(_ base: String, existing: [StashDataset]) -> String {
        let names = Set(existing.map(\.name))
        var number = existing.count + 1
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }
}
