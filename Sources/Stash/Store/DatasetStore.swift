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

    static func freeName(_ base: String, existing: [StashDataset]) -> String {
        let names = Set(existing.map(\.name))
        var number = existing.count + 1
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }
}
