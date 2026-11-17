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
        let saved = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([StashDataset].self, from: $0) } ?? []
        let rest = saved.filter { $0.id != first.id && $0.store != first.store }
        let anchor = saved.first { $0.id == first.id }
            .map { StashDataset(id: first.id, name: $0.name, mark: $0.mark, store: first.store, link: $0.link, packs: $0.packs) } ?? first
        return [anchor] + rest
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

    static func trash(_ dataset: StashDataset, in root: URL = AppPaths.supportDir) {
        let folders = StashSpace.folders(for: dataset, in: root)
        let stores = [dataset.store, dataset.store + "-shm", dataset.store + "-wal"].map { root.appendingPathComponent($0) }
        for source in stores + [folders.images, folders.attachments, folders.profile, StashSpace.sync(for: dataset, in: root)]
            where FileManager.default.fileExists(atPath: source.path) {
            try? FileManager.default.trashItem(at: source, resultingItemURL: nil)
        }
    }

    static func freeName(_ base: String, existing: [StashDataset]) -> String {
        let names = Set(existing.map(\.name))
        var number = existing.count + 1
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }
}
