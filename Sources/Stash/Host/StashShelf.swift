import Core
import Foundation
import Observation
import SwiftData

@MainActor @Observable
public final class StashShelf {
    public let space: StashSpace
    public internal(set) var datasets: [StashDataset]
    public private(set) var currentID: String
    public private(set) var signals: [String: DatasetSignal]
    public internal(set) var status: [String: SyncStatus] = [:]
    var prepared: [String: PreparedSync] = [:]
    @ObservationIgnored public var sourcePorts: (@MainActor () -> [any DatasetSourcePort])? {
        didSet { startClocks() }
    }
    @ObservationIgnored var clocks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored var fullPulled: Set<String> = []
    @ObservationIgnored var downloaded: [String: Set<String>] = [:]
    @ObservationIgnored var hosts: [String: StashHost] = [:]
    @ObservationIgnored var packCache: [Pack]?
    @ObservationIgnored var packsRoot: URL?
    @ObservationIgnored var gait: Gait = .playful
    var packStamp = 0
    @ObservationIgnored public var reveal: (Bool) -> Void = { _ in }
    @ObservationIgnored let store: DatasetStore
    @ObservationIgnored private let signalStore: SignalStore
    @ObservationIgnored private let defaults: UserDefaults

    public private(set) static weak var active: StashShelf?

    public convenience init() throws {
        try self.init(space: .diy, defaults: .standard, packs: AppPaths.packsDir)
        activate()
    }

    public convenience init(space: StashSpace) throws {
        try self.init(space: space, defaults: .standard, packs: AppPaths.packsDir)
    }

    init(space: StashSpace, defaults: UserDefaults, packs: URL? = nil) throws {
        try FileManager.default.createDirectory(at: space.root, withIntermediateDirectories: true)
        self.space = space
        packsRoot = packs
        store = .live(space)
        signalStore = SignalStore(url: space.signalsFile)
        self.defaults = defaults
        signals = signalStore.load()
        let loaded = store.load()
        datasets = loaded
        let remembered = defaults.string(forKey: space.currentKey)
        currentID = loaded.contains { $0.id == remembered } ? remembered ?? space.first.id : space.first.id
        register(try StashHost(dataset: loaded[0], root: space.root))
        if currentID != space.first.id, (try? host(for: currentID)) == nil { currentID = space.first.id }
    }

    public var dataset: StashDataset { datasets.first { $0.id == currentID } ?? datasets[0] }

    public var current: StashHost { (try? host(for: currentID)) ?? hosts[space.first.id]! }

    public var first: StashHost { hosts[space.first.id]! }

    public var others: [StashDataset] { datasets.filter { $0.id != currentID } }

    public func folders(for dataset: StashDataset) -> (images: URL, attachments: URL, profile: URL) {
        space.folders(for: dataset)
    }

    public func activate() {
        Self.active = self
        attachDiagnostics()
        aim()
    }

    public func choose(_ id: String) {
        guard datasets.contains(where: { $0.id == id }), (try? host(for: id)) != nil else { return }
        currentID = id
        defaults.set(id, forKey: space.currentKey)
        hosts[id]?.app.failure = nil
        if Self.active === self { aim() }
    }

    public func alerting(_ id: String) -> Bool { (signals[id]?.alert ?? false) || (status[id]?.alert ?? false) }

    public func hint(_ id: String) -> String? {
        let parts = [status[id]?.hint, signals[id]?.hint].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    public var alerts: Int { datasets.filter { alerting($0.id) }.count }

    public func clearPicked() {
        for host in hosts.values { host.clearPicked() }
    }

    @discardableResult
    public func create(name: String? = nil) -> StashDataset? {
        let shown = name ?? DatasetStore.freeName("Datensatz", existing: datasets)
        let dataset = DatasetStore.next(name: shown, existing: datasets)
        guard let host = try? StashHost(dataset: dataset, root: space.root) else { return nil }
        register(host)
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
        guard let result = read(inventory, table: table, mapping: mapping, into: host) else {
            remove(dataset.id)
            return nil
        }
        return result
    }

    public func fill(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping) -> SourceResult? {
        let host = first
        guard datasets.count == 1, (try? host.context.fetchCount(FetchDescriptor<Item>())) == 0 else {
            return create(from: inventory, table: table, mapping: mapping, name: inventory.name)
        }
        return read(inventory, table: table, mapping: mapping, into: host)
    }

    public func remove(_ id: String) {
        guard id != space.first.id, let dataset = datasets.first(where: { $0.id == id }) else { return }
        if currentID == id { choose(space.first.id) }
        stopClock(id)
        status[id] = nil
        prepared[id] = nil
        downloaded[id] = nil
        hosts[id] = nil
        datasets.removeAll { $0.id == id }
        store.save(datasets)
        signals[id] = nil
        signalStore.save(signals)
        DatasetStore.shelve(dataset, in: space.root)
    }

    @discardableResult
    public static func shelve(_ space: StashSpace) -> Bool {
        let root = space.root.standardizedFileURL
        guard !space.isDIY, root != StashSpace.diy.root.standardizedFileURL,
              FileManager.default.fileExists(atPath: root.path) else { return false }
        let aside = root.deletingLastPathComponent().appendingPathComponent("Entfernt", isDirectory: true)
            .appendingPathComponent(space.id + "-" + String(Int(Date().timeIntervalSince1970)), isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: aside.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: root, to: aside)
            return true
        } catch {
            return false
        }
    }

    func read(_ inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, into host: StashHost,
              origin: OriginStamp? = nil) -> SourceResult? {
        let folders = folders(for: host.dataset)
        guard let result = SourceImportStore.write(inventory, table: table, mapping: mapping, into: host.context, images: folders.images,
                                                   attachments: folders.attachments, origin: origin ?? .file(inventory.name)) else { return nil }
        SourceImportStore.saveProfile(mapping, dataset: host.dataset, root: space.root)
        host.app.profile = mapping
        let pack = adopt(mapping.pack, in: host.dataset.id)
        equip(host)
        host.reportSource(result, pack: pack)
        return result
    }

    private func record(_ signal: DatasetSignal, for id: String) {
        let next = signal.alert ? signal : nil
        guard signals[id] != next else { return }
        signals[id] = next
        signalStore.save(signals)
    }

    private func register(_ host: StashHost) {
        let id = host.dataset.id
        let known = signals[id] ?? DatasetSignal()
        host.app.review = known.review
        host.app.failure = known.failure
        host.app.reveal = { [weak self] in self?.reveal($0) }
        host.app.signal = { [weak self] in self?.record($0, for: id) }
        host.app.shelf = self
        host.app.link = datasets.first { $0.id == id }?.link ?? host.dataset.link
        host.app.profile = SourceImportStore.loadProfile(host.dataset, root: space.root)
        hosts[id] = host
        equip(host)
        if let active = Self.active, active !== self { active.attachDiagnostics() }
    }

    private func aim() {
        ImageStore.use(dataset, root: space.root)
        AttachmentStore.use(dataset, root: space.root)
    }

    private func attachDiagnostics() {
        DiagnosticsRelay.shared.attach(DiagnosticsStore(url: space.diagnostics))
        DiagnosticsRelay.shared.onSaveFailure { [weak self] error in
            Task { @MainActor in self?.current.failSave(error) }
        }
    }

    func host(for id: String) throws -> StashHost {
        if let host = hosts[id] { return host }
        guard let dataset = datasets.first(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        let host = try StashHost(dataset: dataset, root: space.root)
        register(host)
        return host
    }
}
