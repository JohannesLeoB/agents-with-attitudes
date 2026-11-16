@testable import Stash
import XCTest

final class StashTests: XCTestCase {
    private func temporaryStore() -> DatasetStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return DatasetStore(url: folder.appendingPathComponent("datasets.json"))
    }

    func testWithoutAFileTheFirstDatasetIsTheExistingStore() {
        let loaded = temporaryStore().load()
        XCTAssertEqual(loaded, [StashDataset.first])
        XCTAssertEqual(loaded.first?.store, "DIYStash.store")
    }

    func testARenamedFirstDatasetKeepsItsStore() {
        let store = temporaryStore()
        var first = StashDataset.first
        first.name = "Werkstatt"
        store.save([first])
        XCTAssertEqual(store.load().first?.name, "Werkstatt")
        XCTAssertEqual(store.load().first?.store, StashDataset.first.store)
    }

    func testNoOtherDatasetMayUseTheFirstStore() {
        let store = temporaryStore()
        let intruder = StashDataset(id: "x", name: "Fremd", mark: "F", store: StashDataset.first.store)
        let moved = StashDataset(id: StashDataset.first.id, name: "Haupt", mark: "H", store: "anders.store")
        store.save([moved, intruder])
        XCTAssertEqual(store.load().map(\.store), [StashDataset.first.store])
        XCTAssertEqual(store.load().first?.name, "Haupt")
    }

    func testEachDatasetHasItsOwnImageFolder() {
        let other = DatasetStore.next(name: "Muster", existing: [.first])
        XCTAssertEqual(StashDataset.first.images, "Images")
        XCTAssertNotEqual(other.images, StashDataset.first.images)
    }

    func testRemovingADatasetMovesItsFilesAsideInsteadOfDeleting() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let other = DatasetStore.next(name: "Muster", existing: [.first])
        try FileManager.default.createDirectory(at: root.appendingPathComponent(other.images), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: root.appendingPathComponent(other.store))
        try Data("b".utf8).write(to: root.appendingPathComponent(StashDataset.first.store))
        DatasetStore.shelve(other, in: root)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(other.store).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(StashDataset.first.store).path))
        let aside = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Entfernt").path)
        XCTAssertEqual(aside.count, 1)
        let moved = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Entfernt").appendingPathComponent(aside[0]).path)
        XCTAssertEqual(Set(moved), [other.store, other.images])
    }
}
