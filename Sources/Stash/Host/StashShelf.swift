import Foundation
import Observation

@MainActor @Observable
public final class StashShelf {
    public private(set) var datasets: [StashDataset]
    public private(set) var currentID: String
    @ObservationIgnored private var hosts: [String: StashHost] = [:] {
        didSet { for host in hosts.values { host.app.reveal = { [weak self] in self?.reveal($0) } } }
    }
    @ObservationIgnored public var reveal: (Bool) -> Void = { _ in }
    @ObservationIgnored private let store: DatasetStore
    @ObservationIgnored private let defaults: UserDefaults

    static let currentKey = "stash.dataset.current"

    public convenience init() throws {
        try self.init(store: .live, defaults: .standard)
    }

    init(store: DatasetStore, defaults: UserDefaults) throws {
        self.store = store
        self.defaults = defaults
        let loaded = store.load()
        datasets = loaded
        let remembered = defaults.string(forKey: Self.currentKey)
        currentID = loaded.contains { $0.id == remembered } ? remembered ?? StashDataset.first.id : StashDataset.first.id
        hosts[StashDataset.first.id] = try StashHost(dataset: loaded[0])
        if currentID != StashDataset.first.id, (try? host(for: currentID)) == nil { currentID = StashDataset.first.id }
        ImageStore.use(dataset)
        AttachmentStore.use(dataset)
        DiagnosticsRelay.shared.onSaveFailure { [weak self] error in
            Task { @MainActor in self?.current.failSave(error) }
        }
    }

    public var dataset: StashDataset { datasets.first { $0.id == currentID } ?? datasets[0] }

    public var current: StashHost { (try? host(for: currentID)) ?? hosts[StashDataset.first.id]! }

    public var first: StashHost { hosts[StashDataset.first.id]! }

    public var others: [StashDataset] { datasets.filter { $0.id != currentID } }

    public func choose(_ id: String) {
        guard datasets.contains(where: { $0.id == id }), (try? host(for: id)) != nil else { return }
        currentID = id
        defaults.set(id, forKey: Self.currentKey)
        ImageStore.use(dataset)
        AttachmentStore.use(dataset)
    }

    public func clearPicked() {
        for host in hosts.values { host.clearPicked() }
    }

    @discardableResult
    public func create(name: String? = nil) -> StashDataset? {
        let shown = name ?? DatasetStore.freeName("Datensatz", existing: datasets)
        let dataset = DatasetStore.next(name: shown, existing: datasets)
        guard let host = try? StashHost(dataset: dataset) else { return nil }
        hosts[dataset.id] = host
        datasets.append(dataset)
        store.save(datasets)
        choose(dataset.id)
        return dataset
    }

    public func rename(_ id: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let index = datasets.firstIndex(where: { $0.id == id }) else { return }
        datasets[index].name = trimmed
        datasets[index].mark = StashDataset.mark(of: trimmed)
        store.save(datasets)
        hosts[id]?.rename(trimmed)
    }

    nonisolated public static func readSource(_ urls: [URL], scratch: URL) throws -> SourceInventory {
        try SourceEngine.read(urls, scratch: scratch)
    }

    public static func suggest(_ table: SourceTable, in inventory: SourceInventory, packs: [PackProfile]? = nil) -> SourceMapping {
        let suggested = SourceEngine.suggest(table, images: inventory.images)
        let profiles = (inventory.kassette.map { [$0] } ?? []) + (packs ?? PackStore.load())
        for profile in profiles {
            if let columns = PackStore.apply(profile, to: suggested, table: table) {
                return SourceMapping(source: inventory.name, table: table.name, columns: columns, pack: profile.name)
            }
        }
        return SourceMapping(source: inventory.name, table: table.name, columns: suggested)
    }

    public func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String) -> SourceResult? {
        guard let dataset = create(name: name), let host = hosts[dataset.id] else { return nil }
        guard let result = SourceImportStore.write(inventory, table: table, mapping: mapping, into: host.context) else {
            remove(dataset.id)
            return nil
        }
        SourceImportStore.saveProfile(mapping, dataset: dataset)
        host.reportSource(result)
        return result
    }

    public func remove(_ id: String) {
        guard id != StashDataset.first.id, let dataset = datasets.first(where: { $0.id == id }) else { return }
        if currentID == id { choose(StashDataset.first.id) }
        hosts[id] = nil
        datasets.removeAll { $0.id == id }
        store.save(datasets)
        DatasetStore.shelve(dataset)
    }

    private func host(for id: String) throws -> StashHost {
        if let host = hosts[id] { return host }
        guard let dataset = datasets.first(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        let host = try StashHost(dataset: dataset)
        hosts[id] = host
        return host
    }
}
