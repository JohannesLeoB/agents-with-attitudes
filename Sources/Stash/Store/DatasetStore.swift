import Foundation

public struct DatasetStore {
    public let url: URL
    public let first: Dataset

    public init(url: URL, first: Dataset = .first) {
        self.url = url
        self.first = first
    }

    public static func live(_ space: StashSpace) -> DatasetStore { DatasetStore(url: space.datasetsFile, first: space.first) }

    public func load() throws -> [Dataset] {
        let stored = FileManager.default.fileExists(atPath: url.path) ? try JSONDecoder().decode([Dataset].self, from: Data(contentsOf: url)) : []
        let saved = stored.map { dataset in
            var current = dataset
            current.packs = dataset.packs.map(PackStore.currentID)
            return current
        }
        if saved != stored { try save(saved) }
        let rest = saved.filter { $0.id != first.id && $0.store != first.store }
        let anchor = saved.first { $0.id == first.id }
            .map { Dataset(id: first.id, name: $0.name, mark: $0.mark, store: first.store, link: $0.link, packs: $0.packs) } ?? first
        return [anchor] + rest
    }

    public func save(_ datasets: [Dataset]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(datasets).write(to: url, options: .atomic)
    }

    public static func next(name: String, existing: [Dataset]) -> Dataset {
        let id = UUID().uuidString.prefix(8).lowercased()
        return Dataset(id: String(id), name: name, mark: Dataset.mark(of: name), store: "Datensatz-\(id).store")
    }

    public static func trash(_ dataset: Dataset, in root: URL = AppPaths.supportDir) {
        let folders = StashSpace.folders(for: dataset, in: root)
        let stores = [dataset.store, dataset.store + "-shm", dataset.store + "-wal"].map { root.appendingPathComponent($0) }
        for source in stores + [folders.images, folders.attachments, folders.profile, StashSpace.sync(for: dataset, in: root)]
            where FileManager.default.fileExists(atPath: source.path) {
            try? FileManager.default.trashItem(at: source, resultingItemURL: nil)
        }
    }

    public static func freeName(_ base: String, existing: [Dataset]) -> String {
        let names = Set(existing.map(\.name))
        var number = existing.count + 1
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }
}
