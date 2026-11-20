import Core
import Foundation
import Observation

@MainActor
@Observable
public final class MediaFolderState {
    public static let scanBreath: Duration = .milliseconds(250)
    public static let renameMemory: TimeInterval = 10

    public let id: String
    public private(set) var folder: DatasetFolder
    public private(set) var root: MediaRoot?
    public private(set) var unreachable = false
    public private(set) var scanning = false
    public private(set) var listing = MediaListing()
    public private(set) var folders: [MediaFolderLine] = []
    public private(set) var fields: [String: MediaFields] = [:]
    public private(set) var sidecarStatus: MediaSidecarStatus = .loaded
    public private(set) var selected: MediaFile?
    public private(set) var failure: MediaFailure?
    public private(set) var failureSerial = 0
    public private(set) var listed = false
    public var query = MediaQuery() {
        didSet { if query != oldValue { refresh() } }
    }
    public var tiles = false
    public var searching = false
    @ObservationIgnored public var renewed: (Data) -> Void = { _ in }
    @ObservationIgnored private var files: [MediaFile] = []
    @ObservationIgnored private var index: [String: Int] = [:]
    @ObservationIgnored private var store: MediaFieldStore?
    @ObservationIgnored private var stream: FolderEventStream?
    @ObservationIgnored private var scan: Task<Void, Never>?
    @ObservationIgnored private var factsRun: Task<Void, Never>?
    @ObservationIgnored private var refreshRun: Task<Void, Never>?
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var foldersDirty = true
    @ObservationIgnored private var removedRecently: [UInt64: (id: String, at: Date)] = [:]

    public init(id: String, folder: DatasetFolder) {
        self.id = id
        self.folder = folder
    }

    public var shown: [MediaFile] { listing.shown }

    public func file(_ id: String) -> MediaFile? { index[id].map { files[$0] } }

    public func open() {
        guard root == nil else { return }
        guard let remembered = FolderBookmarkStore.open(folder.bookmark), FileManager.default.fileExists(atPath: remembered.url.path) else {
            unreachable = true
            return
        }
        if let renewed = remembered.renewed {
            folder.bookmark = renewed
            self.renewed(renewed)
        }
        unreachable = false
        let root = MediaRoot(remembered.url)
        self.root = root
        store = MediaFieldStore(file: root.url(of: folder.sidecar))
        watch(root)
        loadSidecar()
        reload()
    }

    public func close() {
        stream?.stop()
        stream = nil
        scan?.cancel()
        factsRun?.cancel()
        refreshRun?.cancel()
        refreshRun = nil
        root = nil
    }

    public func retry() {
        close()
        open()
    }

    public func reconnect(_ next: DatasetFolder) {
        close()
        folder = next
        files = []
        index = [:]
        fields = [:]
        selected = nil
        listing = MediaListing()
        folders = []
        listed = false
        query.folder = nil
        open()
    }

    public func rename(sidecar name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != folder.sidecar else { return }
        folder.sidecar = trimmed
        guard let root else { return }
        store = MediaFieldStore(file: root.url(of: trimmed))
        loadSidecar()
        reload()
    }

    public func reload() {
        guard let root else { return }
        scan?.cancel()
        factsRun?.cancel()
        let known = files
        let sidecar = folder.sidecar
        scanning = true
        if known.isEmpty {
            scan = Task { [weak self] in
                for await batch in MediaFolderReader.scan(root, sidecar: sidecar) {
                    guard let self, !Task.isCancelled else { return }
                    self.upsert(batch, removing: [])
                }
                guard !Task.isCancelled else { return }
                self?.finishScan()
            }
        } else {
            scan = Task { [weak self] in
                let fresh = await Task.detached(priority: .userInitiated) { MediaFolderReader.everything(root, below: "", sidecar: sidecar) }.value
                guard let self, !Task.isCancelled else { return }
                let present = Set(fresh.map(\.id))
                self.upsert(fresh, removing: Set(known.map(\.id)).subtracting(present))
                self.finishScan()
            }
        }
    }

    public func select(_ id: String?) {
        selected = id.flatMap(file)
    }

    public func step(_ offset: Int) {
        let list = listing.shown
        guard !list.isEmpty else { return }
        let at = selected.flatMap { current in list.firstIndex { $0.id == current.id } }
        let next = at.map { min(max($0 + offset, 0), list.count - 1) } ?? (offset > 0 ? 0 : list.count - 1)
        selected = list[next]
    }

    public func fields(of id: String) -> MediaFields { fields[id] ?? .empty }

    public func find(_ text: String, limit: Int) -> [MediaFile] {
        Array(MediaListEngine.shown(files, query: MediaQuery(text: text), fields: fields).prefix(limit))
    }

    public func change(_ id: String, to next: MediaFields) {
        let old = fields(of: id)
        guard next != old, let store else { return }
        fields[id] = next.isEmpty ? nil : next
        refresh()
        Task { [weak self] in
            do {
                try await store.write(next, over: old, at: id)
            } catch {
                guard let self else { return }
                if self.fields(of: id) == next { self.fields[id] = old.isEmpty ? nil : old }
                self.fail(error as? MediaFailure ?? .sidecarUnwritable)
            }
        }
    }

    public func fetch(_ id: String) {
        guard let file = file(id), file.cloud else { return }
        MediaFolderReader.download(file.url)
    }

    public func describe(_ id: String, with port: any MediaDescribingPort) async {
        guard let file = file(id), !file.cloud, let found = try? await port.describe(file.url, kind: file.kind) else { return }
        change(id, to: fields(of: id).filling(from: found))
    }

    public func dismissFailure() {
        failure = nil
    }

    private func fail(_ failure: MediaFailure) {
        self.failure = failure
        failureSerial += 1
    }

    private func finishScan() {
        scanning = false
        refresh()
        readFacts()
    }

    private func watch(_ root: MediaRoot) {
        let events = FolderEventStream(path: root.watched) { [weak self] events in
            Task { @MainActor [weak self] in self?.handle(events) }
        }
        events.start()
        stream = events
    }

    private func loadSidecar() {
        guard let store else { return }
        Task { [weak self] in
            let read = await store.read()
            guard let self else { return }
            self.fields = read.fields
            self.sidecarStatus = read.status
            self.refresh()
        }
    }

    private func handle(_ events: [FolderEvent]) {
        guard let root else { return }
        if !FileManager.default.fileExists(atPath: root.url.path) {
            close()
            unreachable = true
            return
        }
        if events.contains(where: \.rescan) {
            reload()
            return
        }
        let paths = Set(events.compactMap { root.relative($0.path) }).filter { !$0.isEmpty }
        if paths.contains(folder.sidecar) { loadSidecar() }
        let changed = paths.subtracting([folder.sidecar])
        guard !changed.isEmpty else { return }
        let sidecar = folder.sidecar
        let known = Set(index.keys)
        Task { [weak self] in
            let found = await Task.detached(priority: .userInitiated) {
                Self.inspect(changed, root: root, sidecar: sidecar, known: known)
            }.value
            self?.upsert(found.files, removing: found.gone)
            self?.readFacts()
        }
    }

    public nonisolated static func inspect(_ paths: Set<String>, root: MediaRoot, sidecar: String,
                                    known: Set<String>) -> (files: [MediaFile], gone: Set<String>) {
        var files: [String: MediaFile] = [:]
        var gone = Set<String>()
        let outermost = paths.filter { path in !MediaListEngine.ancestors(of: path).contains(where: paths.contains) }
        for path in paths where !MediaFolderReader.insidePackage(path, root: root) {
            switch MediaFolderReader.entry(root.url(of: path), root: root, sidecar: sidecar) {
            case .file(let file): files[file.id] = file
            case .folder:
                guard outermost.contains(path) else { continue }
                let below = MediaFolderReader.everything(root, below: path, sidecar: sidecar)
                let present = Set(below.map(\.id))
                for file in below { files[file.id] = file }
                gone.formUnion(known.filter { $0.hasPrefix(path + MediaListEngine.separator) && !present.contains($0) })
            case .missing, .skipped:
                gone.insert(path)
                gone.formUnion(known.filter { $0.hasPrefix(path + MediaListEngine.separator) })
            }
        }
        return (Array(files.values), gone.intersection(known))
    }

    private func upsert(_ incoming: [MediaFile], removing gone: Set<String>) {
        let now = Date()
        removedRecently = removedRecently.filter { now.timeIntervalSince($0.value.at) < Self.renameMemory }
        var removed: [MediaFile] = []
        if !gone.isEmpty {
            removed = files.filter { gone.contains($0.id) }
            files.removeAll { gone.contains($0.id) }
            index = Dictionary(uniqueKeysWithValues: files.enumerated().map { ($0.element.id, $0.offset) })
            for file in removed {
                if let identity = file.identity { removedRecently[identity] = (file.id, now) }
            }
        }
        var moves: [String: String] = [:]
        for var file in incoming {
            if let at = index[file.id] {
                if files[at].sameContent(as: file) { file.facts = files[at].facts }
                files[at] = file
            } else {
                if let identity = file.identity, let before = removedRecently.removeValue(forKey: identity), before.id != file.id {
                    moves[before.id] = file.id
                }
                index[file.id] = files.count
                files.append(file)
            }
        }
        if !moves.isEmpty { follow(moves) }
        if let current = selected {
            selected = file(moves[current.id] ?? current.id)
        }
        foldersDirty = true
        refresh()
    }

    private func follow(_ moves: [String: String]) {
        for (from, to) in moves {
            guard let entry = fields[from], fields[to] == nil else { continue }
            fields[to] = entry
            fields[from] = nil
        }
        guard let store else { return }
        Task { [weak self] in
            do {
                try await store.move(moves)
            } catch {
                self?.fail(error as? MediaFailure ?? .sidecarUnwritable)
            }
        }
    }

    private func readFacts() {
        let due = files.filter(\.factsDue)
        guard !due.isEmpty else { return }
        factsRun?.cancel()
        let ids = Dictionary(due.map { ($0.stamp, $0.id) }, uniquingKeysWith: { first, _ in first })
        factsRun = Task { [weak self] in
            for await chunk in MediaFactsReader.stream(due) {
                guard let self, !Task.isCancelled else { return }
                for read in chunk {
                    guard let id = ids[read.stamp], let at = self.index[id], self.files[at].stamp == read.stamp else { continue }
                    self.files[at].facts = read.facts
                    if self.selected?.id == id { self.selected = self.files[at] }
                }
                self.refresh()
            }
        }
    }

    private func refresh() {
        dirty = true
        guard refreshRun == nil else { return }
        refreshRun = Task { [weak self] in
            while let self, self.dirty {
                self.dirty = false
                let files = self.files
                let query = self.query
                let fields = self.fields
                let withFolders = self.foldersDirty
                self.foldersDirty = false
                let next = await Task.detached(priority: .userInitiated) {
                    MediaListEngine.listing(files, query: query, fields: fields, withFolders: withFolders)
                }.value
                guard !Task.isCancelled else { return }
                self.adopt(next)
                if !self.scanning, self.root != nil { self.listed = true }
                if self.scanning { try? await Task.sleep(for: Self.scanBreath) }
            }
            self?.refreshRun = nil
        }
    }

    private func adopt(_ next: MediaListing) {
        if let lines = next.folders, lines != folders {
            folders = lines
            if let chosen = query.folder, !lines.contains(where: { $0.path == chosen }), listed { query.folder = nil }
        }
        var trimmed = next
        trimmed.folders = nil
        if trimmed != listing { listing = trimmed }
    }
}
