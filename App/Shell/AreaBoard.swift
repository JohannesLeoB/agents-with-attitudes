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

    init(store: AreaStore, diy: DatasetShelf?, defaults: UserDefaults) {
        self.store = store
        self.defaults = defaults
        let records = store.load()
        var shelves: [String: DatasetShelf] = [:]
        if let diy { shelves[Self.diy] = diy }
        for record in records where record.kind == Self.kind && record.id != Self.diy {
            shelves[record.id] = try? DatasetShelf(space: Self.space(record, in: store), defaults: defaults, packs: AppPaths.packsDir)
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
        return (shelves[Self.diy] == nil ? [] : [Self.diy]) + own
    }

    func title(_ id: String) -> String? { records.first { $0.id == id }?.title }

    func mark(_ id: String) -> String {
        records.first { $0.id == id }?.mark ?? shelves[id]?.space.first.mark ?? ""
    }

    func use(gait: Gait) {
        for shelf in shelves.values { shelf.use(gait: gait) }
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

    @discardableResult
    func create(title: String) -> String {
        let opened = open(title)
        keep(opened.record)
        return opened.record.id
    }

    func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String) -> (id: String, result: SourceResult)? {
        let opened = open(name)
        guard let result = opened.shelf.fill(from: inventory, table: table, mapping: mapping) else {
            opened.shelf.releaseSources()
            discard(opened.record.id)
            try? FileManager.default.removeItem(at: opened.shelf.space.root)
            return nil
        }
        keep(opened.record)
        return (opened.record.id, result)
    }

    func rename(_ id: String, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        if let index = records.firstIndex(where: { $0.id == id }) {
            if trimmed.isEmpty {
                guard id == Self.diy else { return }
                records.remove(at: index)
            } else {
                records[index].title = trimmed
                records[index].mark = AreaRecord.mark(of: trimmed)
            }
        } else if id == Self.diy, !trimmed.isEmpty {
            records.append(AreaRecord(id: id, kind: Self.kind, title: trimmed, mark: AreaRecord.mark(of: trimmed), created: Date()))
        } else {
            return
        }
        store.save(records)
        changed()
    }

    func remove(_ id: String) {
        guard let record = records.first(where: { $0.id == id }) else { return }
        records.removeAll { $0.id == id }
        store.save(records)
        shelves[id]?.releaseSources()
        discard(id)
        try? FileManager.default.trashItem(at: Self.space(record, in: store).root, resultingItemURL: nil)
    }

    private func open(_ title: String) -> (record: AreaRecord, shelf: DatasetShelf) {
        let record = AreaRecord.make(kind: Self.kind, title: title.trimmingCharacters(in: .whitespaces), existing: records)
        let shelf = try! DatasetShelf(space: Self.space(record, in: store), defaults: defaults, packs: AppPaths.packsDir)
        configure(shelf)
        shelves[record.id] = shelf
        return (record, shelf)
    }

    private func keep(_ record: AreaRecord) {
        records.append(record)
        store.save(records)
        changed()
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
