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

    func testSavedDatasetsComeBackAndTheFirstStaysFirst() {
        let store = temporaryStore()
        let other = DatasetStore.next(name: "Materialmuster", existing: [.first])
        store.save([other, .first])
        XCTAssertEqual(store.load(), [.first, other])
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

    func testANewDatasetGetsItsOwnStore() {
        let made = DatasetStore.next(name: "Lieferanten", existing: [.first])
        XCTAssertNotEqual(made.store, StashDataset.first.store)
        XCTAssertNotEqual(made.id, StashDataset.first.id)
        XCTAssertTrue(made.store.hasSuffix(".store"))
    }

    func testFreeNamesDoNotRepeat() {
        let taken = [StashDataset.first, StashDataset(id: "a", name: "Datensatz 2", mark: "D2", store: "a.store")]
        XCTAssertEqual(DatasetStore.freeName("Datensatz", existing: taken), "Datensatz 3")
    }

    func testTheMarkComesFromTheName() {
        XCTAssertEqual(StashDataset.mark(of: "Teppich Lager"), "TL")
        XCTAssertEqual(StashDataset.mark(of: "seifen"), "S")
        XCTAssertEqual(StashDataset.mark(of: "  "), "?")
    }
}
