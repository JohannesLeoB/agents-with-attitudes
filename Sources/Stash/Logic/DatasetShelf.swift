import Chrome
import Core
import Foundation
import Observation
import SwiftData

@MainActor @Observable
public final class DatasetShelf {
    public let space: StashSpace
    public internal(set) var datasets: [Dataset]
    public private(set) var currentID: String
    public private(set) var signals: [String: DatasetSignal]
    public internal(set) var status: [String: SyncStatus] = [:]
    public var prepared: [String: PreparedSync] = [:]
    @ObservationIgnored public var sourcePorts: (@MainActor () -> [any DatasetConnectorPort])? {
        didSet { startClocks() }
    }
    @ObservationIgnored public let clock = CadenceClock<String>()
    @ObservationIgnored public var fullPulled: Set<String> = []
    @ObservationIgnored public var hosts: [String: StashHost] = [:]
    @ObservationIgnored public var media: [String: MediaFolderState] = [:]
    @ObservationIgnored var watches: [String: FolderEventStream] = [:]
    @ObservationIgnored var writes: [String: Task<Void, Never>] = [:]
    @ObservationIgnored var synced: [String: DatasetRows] = [:]
    @ObservationIgnored var saves: [String: NSObjectProtocol] = [:]
    public internal(set) var loadedPacks: [Pack]
    @ObservationIgnored public let packsRoot: URL?
    @ObservationIgnored let protocolTexts = Texts()
    @ObservationIgnored let diagnostics: DiagnosticsStore
    @ObservationIgnored public var reveal: (Bool) -> Void = { _ in }
    @ObservationIgnored public var projectReferences: @MainActor () -> [ProjectReference] = { [] }
    @ObservationIgnored public let store: DatasetStore
    @ObservationIgnored private let signalStore: SignalStore
    @ObservationIgnored private var signalsUnreadable = false
    @ObservationIgnored private let defaults: UserDefaults
    public private(set) var listFailure: StashError?

    public private(set) static weak var active: DatasetShelf?

    public convenience init() throws {
        try self.init(space: .diy, defaults: .standard, packs: AppPaths.packsDir)
        activate()
    }

    public init(space: StashSpace, defaults: UserDefaults, packs: URL? = nil) throws {
        try FileManager.default.createDirectory(at: space.root, withIntermediateDirectories: true)
        self.space = space
        packsRoot = packs
        loadedPacks = packs.map { PackStore.packs(root: $0) } ?? []
        store = .live(space)
        signalStore = SignalStore(url: space.signalsFile)
        diagnostics = DiagnosticsStore(url: space.diagnostics)
        self.defaults = defaults
        let unreadable = StashError("stash.dataset.listUnreadable", space.datasetsFile.lastPathComponent)
        var failure: StashError?
        do { signals = try signalStore.load() } catch {
            signals = [:]
            signalsUnreadable = true
            Log.failure("SignalsUnreadable", detail: String(describing: error))
        }
        let loaded: [Dataset]
        do { loaded = try store.load() } catch {
            loaded = [space.first]
            failure = unreadable
            Log.failure("DatasetsUnreadable", detail: String(describing: error))
        }
        listFailure = failure
        datasets = loaded
        let remembered = defaults.string(forKey: space.currentKey)
        currentID = loaded.contains { $0.id == remembered } ? remembered ?? space.first.id : space.first.id
        register(try StashHost(dataset: loaded[0], root: space.root, defaults: defaults))
        if currentID != space.first.id, !opens(currentID) { currentID = space.first.id }
    }

    public var dataset: Dataset { datasets.first { $0.id == currentID } ?? datasets[0] }

    public var current: StashHost { hosts[currentID] ?? first }

    public var first: StashHost { hosts[space.first.id]! }

    public var others: [Dataset] { datasets.filter { $0.id != currentID } }

    public func folders(for dataset: Dataset) -> (images: URL, attachments: URL, profile: URL) {
        space.folders(for: dataset)
    }

    public func activate() {
        Self.active = self
    }

    public func choose(_ id: String) {
        guard opens(id) else { return }
        currentID = id
        defaults.set(id, forKey: space.currentKey)
        hosts[id]?.app.failure = nil
    }

    public func alerting(_ id: String) -> Bool { (signals[id]?.alert ?? false) || (status[id]?.alert ?? false) }

    public func hint(_ id: String, _ appearance: Appearance) -> String? {
        let parts = [status[id]?.hint(appearance)].compactMap { $0 } + (signals[id]?.phrases ?? []).map(appearance.say)
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    public var alerts: Int { datasets.filter { alerting($0.id) }.count }

    public func clearPicked() {
        for host in hosts.values { host.clearPicked() }
    }

    public func freeName(_ base: String) -> String { DatasetStore.freeName(base, existing: datasets) }

    @discardableResult
    public func create(name: String) throws -> Dataset {
        if let listFailure { throw listFailure }
        let dataset = DatasetStore.next(name: name, existing: datasets)
        let host = try StashHost(dataset: dataset, root: space.root, defaults: defaults)
        do { try store.save(datasets + [dataset]) } catch {
            DatasetStore.trash(dataset, in: space.root)
            throw error
        }
        datasets.append(dataset)
        register(host)
        choose(dataset.id)
        Task { @MainActor [weak self] in self?.adoptFolders() }
        return dataset
    }

    public func rename(_ id: String, to name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let index = datasets.firstIndex(where: { $0.id == id }) else { return }
        if let listFailure { throw listFailure }
        var next = datasets
        next[index].name = trimmed
        next[index].mark = Dataset.mark(of: trimmed)
        try store.save(next)
        datasets = next
        hosts[id]?.rename(trimmed)
    }

    nonisolated public static func readSource(_ urls: [URL], scratch: URL) throws -> SourceInventory {
        try SourceEngine.read(urls, scratch: scratch)
    }

    public static func suggest(_ table: SourceTable, in inventory: SourceInventory, packs: [PackProfile]? = nil) -> SourceMapping {
        let suggested = SourceEngine.suggest(table, images: inventory.images)
        let profiles = (inventory.enclosedProfile.map { [$0] } ?? []) + (packs ?? PackStore.load())
        for profile in profiles {
            if let columns = PackStore.apply(profile, to: suggested, table: table) {
                return SourceMapping(source: inventory.name, table: table.name, columns: columns, pack: profile.name)
            }
        }
        return SourceMapping(source: inventory.name, table: table.name, columns: suggested)
    }

    public func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String) throws -> SourceResult? {
        let dataset = try create(name: name)
        guard let host = hosts[dataset.id] else { return nil }
        guard let result = read(inventory, table: table, mapping: mapping, into: host) else {
            try remove(dataset.id)
            return nil
        }
        return result
    }

    public func fill(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping) throws -> SourceResult? {
        let host = first
        guard datasets.count == 1, (try? host.context.fetchCount(FetchDescriptor<Item>())) == 0 else {
            return try create(from: inventory, table: table, mapping: mapping, name: inventory.name)
        }
        return read(inventory, table: table, mapping: mapping, into: host)
    }

    public func remove(_ id: String) throws {
        guard id != space.first.id, let dataset = datasets.first(where: { $0.id == id }) else { return }
        if let listFailure { throw listFailure }
        try store.save(datasets.filter { $0.id != id })
        if currentID == id { choose(space.first.id) }
        clock.stop(id)
        release(id, trashing: dataset.link)
        media.removeValue(forKey: id)?.close()
        status[id] = nil
        prepared[id] = nil
        if let host = hosts.removeValue(forKey: id) { DiagnosticsRelay.shared.unregister(host.context) }
        datasets.removeAll { $0.id == id }
        signals[id] = nil
        saveSignals()
        DatasetStore.trash(dataset, in: space.root)
    }

    public func read(_ inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, into host: StashHost,
              origin: OriginStamp? = nil) -> SourceResult? {
        let folders = folders(for: host.dataset)
        guard let result = SourceImportStore.write(inventory, table: table, mapping: mapping, into: host.context, images: folders.images,
                                                   attachments: folders.attachments, origin: origin ?? .file(inventory.name)) else { return nil }
        do {
            try SourceImportStore.saveProfile(mapping, dataset: host.dataset, root: space.root)
            host.app.profile = mapping
        } catch {
            host.app.fail(error, title: Phrase("stash.profile.unsaved"))
        }
        let pack = adopt(mapping.pack, in: host.dataset.id)
        equip(host)
        host.reportSource(result, pack: pack)
        return result
    }

    private func record(_ signal: DatasetSignal, for id: String) {
        let next = signal.alert ? signal : nil
        guard signals[id] != next else { return }
        signals[id] = next
        saveSignals()
    }

    private func saveSignals() {
        guard !signalsUnreadable else { return }
        do { try signalStore.save(signals) } catch { Log.failure("SignalsUnsaved", detail: String(describing: error)) }
    }

    func keep(_ next: [Dataset]) throws {
        if let listFailure { throw listFailure }
        try store.save(next)
        datasets = next
    }

    func failList(_ error: any Error) {
        current.app.fail(error, title: Phrase("stash.dataset.unsaved"))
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
        host.app.profile = try? SourceImportStore.loadProfile(host.dataset, root: space.root)
        host.app.diagnostics = diagnostics
        DiagnosticsRelay.shared.register(host.context, port: diagnostics) { [weak host] error, key in
            Task { @MainActor in host?.failSave(error, key: key) }
        }
        host.restoreRescued()
        hosts[id] = host
        equip(host)
        follow(host)
    }

    public func opens(_ id: String) -> Bool {
        guard let dataset = datasets.first(where: { $0.id == id }) else { return false }
        return dataset.isFolder || (try? host(for: id)) != nil
    }

    public func host(for id: String) throws -> StashHost {
        if let host = hosts[id] { return host }
        guard let dataset = datasets.first(where: { $0.id == id }), !dataset.isFolder else { throw CocoaError(.fileNoSuchFile) }
        let host = try StashHost(dataset: dataset, root: space.root, defaults: defaults)
        register(host)
        return host
    }
}
