import AppKit
import Core
import Observation

@MainActor
@Observable
final class DataFlowFeed {
    private(set) var entries: [DataFlowEntry] = []
    private(set) var lost = 0
    var connector: String?
    @ObservationIgnored private var tokens: [NSObjectProtocol] = []
    @ObservationIgnored private var loading: Task<Void, Never>?

    init() {
        let center = NotificationCenter.default
        tokens = [
            center.addObserver(forName: DataFlowStore.recorded, object: nil, queue: .main) { [weak self] note in
                let entry = note.userInfo?[DataFlowStore.entryKey] as? DataFlowEntry
                MainActor.assumeIsolated { self?.add(entry) }
            },
            center.addObserver(forName: DataFlowStore.lost, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.lost += 1 }
            },
        ]
        load()
    }

    isolated deinit {
        loading?.cancel()
        for token in tokens { NotificationCenter.default.removeObserver(token) }
    }

    var connectors: [String] { Set(entries.map(\.connector)).sorted() }

    var shown: [DataFlowEntry] {
        let picked = connector.map { wanted in entries.filter { $0.connector == wanted } } ?? entries
        return picked.filter(\.failed) + picked.filter { !$0.failed }
    }

    var undone: Set<String> { Set(entries.compactMap(\.undoes)) }

    var open: Int {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.connector + "|" + $0.thing).inserted && $0.failed }.count
    }

    func seen() {
        lost = 0
    }

    private func add(_ entry: DataFlowEntry?) {
        guard let entry, loading == nil else { return load() }
        entries.insert(entry, at: 0)
    }

    func load() {
        loading?.cancel()
        loading = Task { [weak self] in
            let read = await Task.detached(priority: .utility) { DataFlowStore.shared.entries() }.value
            guard !Task.isCancelled else { return }
            self?.entries = read
            self?.loading = nil
        }
    }

    func reveal() {
        let folder = DataFlowStore.shared.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
