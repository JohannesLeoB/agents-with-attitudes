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
    private(set) var records: [AreaRecord]
    private(set) var shelves: [String: StashShelf]
    var focus: String?
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var configure: (StashShelf) -> Void = { _ in } {
        didSet { for shelf in shelves.values { configure(shelf) } }
    }

    init(store: AreaStore, diy: StashShelf?) {
        self.store = store
        Self.retire(store)
        let records = store.load()
        var shelves: [String: StashShelf] = [:]
        if let diy { shelves[Self.diy] = diy }
        for record in records where record.kind == Self.kind && record.id != Self.diy {
            if let shelf = try? StashShelf(space: Self.space(record, in: store)) { shelves[record.id] = shelf }
        }
        self.records = records
        self.shelves = shelves
    }

    var ids: [String] {
        let own = records.map(\.id).filter { $0 != Self.diy && shelves[$0] != nil }
        return (shelves[Self.diy] == nil ? [] : [Self.diy]) + own
    }

    func title(_ id: String) -> String? { records.first { $0.id == id }?.title }

    func mark(_ id: String) -> String {
        records.first { $0.id == id }?.mark ?? shelves[id]?.space.first.mark ?? ""
    }

    func removable(_ id: String) -> Bool { id != Self.diy && records.contains { $0.id == id } }

    func directory(_ bundled: AppDirectory) -> AppDirectory {
        bundled.adding(records.filter { $0.id == Self.diy || shelves[$0.id] != nil })
    }

    func freeTitle(_ pattern: String) -> String {
        let taken = Set(records.map(\.title))
        var number = 2
        while taken.contains(PlaceholderEngine.fill(pattern, [String(number)])) { number += 1 }
        return PlaceholderEngine.fill(pattern, [String(number)])
    }

    @discardableResult
    func create(title: String) -> String? {
        guard let opened = open(title) else { return nil }
        return keep(opened.record) ? opened.record.id : nil
    }

    func create(from inventory: SourceInventory, table: SourceTable, mapping: SourceMapping, name: String) -> (id: String, result: SourceResult)? {
        guard let opened = open(name) else { return nil }
        guard let result = opened.shelf.fill(from: inventory, table: table, mapping: mapping) else {
            discard(opened.record.id)
            return nil
        }
        return keep(opened.record) ? (opened.record.id, result) : nil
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
        guard removable(id) else { return }
        records.removeAll { $0.id == id }
        guard store.save(records) else {
            records = store.load()
            return
        }
        discard(id)
    }

    private func open(_ title: String) -> (record: AreaRecord, shelf: StashShelf)? {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let record = AreaRecord.make(kind: Self.kind, title: trimmed, existing: records)
        guard let shelf = try? StashShelf(space: Self.space(record, in: store)) else { return nil }
        configure(shelf)
        shelves[record.id] = shelf
        return (record, shelf)
    }

    private func keep(_ record: AreaRecord) -> Bool {
        records.append(record)
        guard store.save(records) else {
            records.removeAll { $0.id == record.id }
            discard(record.id)
            return false
        }
        changed()
        return true
    }

    private func discard(_ id: String) {
        shelves[id]?.stopClocks()
        if let shelf = shelves[id], StashShelf.active === shelf { shelves[Self.diy]?.activate() }
        shelves[id] = nil
        store.save(retired: store.retired().filter { $0 != id } + [id])
        changed()
    }

    private static func space(_ record: AreaRecord, in store: AreaStore) -> StashSpace {
        .area(id: record.id, title: record.title, mark: record.mark, in: store.areasFolder)
    }

    private static func retire(_ store: AreaStore) {
        let waiting = store.retired()
        guard !waiting.isEmpty else { return }
        let live = Set(store.load().map(\.id))
        let left = waiting.filter { id in
            guard id != diy, !live.contains(id) else { return false }
            let space = StashSpace.area(id: id, title: id, mark: id, in: store.areasFolder)
            guard FileManager.default.fileExists(atPath: space.root.path) else { return false }
            return !StashShelf.shelve(space)
        }
        if left != waiting { store.save(retired: left) }
    }
}
