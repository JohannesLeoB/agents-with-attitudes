import Core
import Foundation
import Observation
import Shell
import Stash

@MainActor
@Observable
final class AreaBoard {
    static let kind = "stash"
    static let diy = "stash"

    @ObservationIgnored let store: AreaStore
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var records: [AreaRecord]
    private(set) var shelves: [String: DatasetShelf]
    private(set) var packs: [PackInfo]
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var configure: (DatasetShelf) -> Void = { _ in } {
        didSet { for shelf in shelves.values { configure(shelf) } }
    }

    @ObservationIgnored private let unreadable: (any Error)?
    @ObservationIgnored private let diyFailed: Bool

    init(store: AreaStore, diy: DatasetShelf?, diyFailed: Bool = false, defaults: UserDefaults) {
        self.store = store
        self.defaults = defaults
        self.diyFailed = diyFailed
        var records: [AreaRecord] = []
        var unreadable: (any Error)?
        do {
            let loaded = try store.load()
            records = loaded.records
            if loaded.dropped > 0 {
                unreadable = store.droppedFailure
                Log.failure("AreasDropped", detail: String(loaded.dropped))
            }
        } catch {
            unreadable = error
            Log.failure("AreasUnreadable", detail: String(describing: error))
        }
        self.unreadable = unreadable
        var shelves: [String: DatasetShelf] = [:]
        if let diy { shelves[Self.diy] = diy }
        for record in records where record.kind == Self.kind && record.id != Self.diy {
            do {
                shelves[record.id] = try DatasetShelf(space: Self.space(record, in: store), defaults: defaults, packs: AppPaths.packsDir)
            } catch {
                Log.failure("AreaUnopened", detail: record.id + " " + String(describing: error))
            }
        }
        self.records = records
        self.shelves = shelves
        packs = DatasetShelf.installed()
    }

    func refreshPacks() {
        packs = DatasetShelf.installed()
        for shelf in shelves.values { shelf.refreshPacks() }
    }

    var ids: [String] {
        let own = records.map(\.id).filter { $0 != Self.diy }
        return (shelves[Self.diy] == nil && !diyFailed ? [] : [Self.diy]) + own
    }

    func title(_ id: String) -> String? { records.first { $0.id == id }?.title }

    func mark(_ id: String) -> String {
        records.first { $0.id == id }?.mark ?? shelves[id]?.space.first.mark ?? ""
    }

    func removable(_ id: String) -> Bool { id != Self.diy && records.contains { $0.id == id } }

    func directory(_ bundled: AreaDirectory) -> AreaDirectory {
        bundled.adding(records.filter { $0.id == Self.diy || shelves[$0.id] != nil })
    }

    func freeTitle(_ pattern: String) -> String {
        let taken = Set(records.map(\.title))
        var number = 2
        while taken.contains(PlaceholderEngine.fill(pattern, [String(number)])) { number += 1 }
        return PlaceholderEngine.fill(pattern, [String(number)])
    }

    func create(title: String) throws -> String {
        let opened = try open(title)
        do { try keep(opened.record) } catch {
            drop(opened)
            throw error
        }
        return opened.record.id
    }

    func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String) throws -> (id: String, result: SourceResult)? {
        let opened = try open(name)
        do {
            guard let result = try opened.shelf.fill(from: inventory, table: table, mapping: mapping) else {
                drop(opened)
                return nil
            }
            try keep(opened.record)
            return (opened.record.id, result)
        } catch {
            drop(opened)
            throw error
        }
    }

    func rename(_ id: String, to title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        var next = records
        if let index = next.firstIndex(where: { $0.id == id }) {
            if trimmed.isEmpty {
                guard id == Self.diy else { return }
                next.remove(at: index)
            } else {
                next[index].title = trimmed
                next[index].mark = AreaRecord.mark(of: trimmed)
            }
        } else if id == Self.diy, !trimmed.isEmpty {
            next.append(AreaRecord(id: id, kind: Self.kind, title: trimmed, mark: AreaRecord.mark(of: trimmed), created: Date()))
        } else {
            return
        }
        try save(next)
        changed()
    }

    func remove(_ id: String) throws {
        guard let record = records.first(where: { $0.id == id }) else { return }
        try save(records.filter { $0.id != id })
        shelves[id]?.releaseSources()
        discard(id)
        try FileManager.default.trashItem(at: Self.space(record, in: store).root, resultingItemURL: nil)
    }

    private func open(_ title: String) throws -> (record: AreaRecord, shelf: DatasetShelf) {
        if let unreadable { throw unreadable }
        let record = AreaRecord.make(kind: Self.kind, title: title.trimmingCharacters(in: .whitespaces), existing: records)
        let shelf = try DatasetShelf(space: Self.space(record, in: store), defaults: defaults, packs: AppPaths.packsDir)
        configure(shelf)
        shelves[record.id] = shelf
        return (record, shelf)
    }

    private func drop(_ opened: (record: AreaRecord, shelf: DatasetShelf)) {
        opened.shelf.releaseSources()
        discard(opened.record.id)
        try? FileManager.default.removeItem(at: opened.shelf.space.root)
    }

    private func keep(_ record: AreaRecord) throws {
        try save(records + [record])
        changed()
    }

    private func save(_ next: [AreaRecord]) throws {
        if let unreadable { throw unreadable }
        try store.save(next)
        records = next
    }

    private func discard(_ id: String) {
        if let shelf = shelves.removeValue(forKey: id) {
            shelf.stopClocks()
            if DatasetShelf.active === shelf { shelves[Self.diy]?.activate() }
        }
        changed()
    }

    private static func space(_ record: AreaRecord, in store: AreaStore) -> StashSpace {
        .area(id: record.id, title: record.title, mark: record.mark, in: store.areasFolder)
    }
}
