@testable import Stash
import SwiftData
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

    private func scratchFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func table(_ text: String) -> SourceTable? {
        guard let folder = try? scratchFolder() else { return nil }
        let file = folder.appendingPathComponent("quelle.csv")
        try? Data(text.utf8).write(to: file)
        return SourceEngine.table(file)
    }

    @MainActor
    private func memoryContainer() throws -> ModelContainer {
        let schema = Schema([Item.self, Relation.self, StockEntry.self, Attachment.self, BomLine.self,
                             Basket.self, BasketLine.self, Checkout.self, CheckoutLine.self,
                             Project.self, ProjectLine.self])
        return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }

    @MainActor
    func testImportNeverFillsInDefaultsAndKeepsPhotoSourceSymbolAndReferenceLink() throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let table = try XCTUnwrap(table("Pos;Artikelbezeichnung;Hersteller;Quelle_Foto;SF_Symbol;Referenzlink;Bilddatei\n1;Schraube;;box_01.jpg;wave.3.backward;https://example.org/a;fehlt.png\n"))
        let mapping = StashShelf.suggest(table, in: SourceInventory(name: "Test"), packs: [])
        let roles = Dictionary(uniqueKeysWithValues: mapping.columns.map { ($0.name, $0.role) })
        XCTAssertEqual(roles["Quelle_Foto"], .photoSource)
        XCTAssertEqual(roles["SF_Symbol"], .symbol)
        XCTAssertEqual(roles["Referenzlink"], .referenceLink)
        XCTAssertEqual(roles["Bilddatei"], .image)
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Test", tables: [table]), table: table, mapping: mapping, into: context))
        let item = try XCTUnwrap(try context.fetch(FetchDescriptor<Item>()).first)
        XCTAssertEqual(item.manufacturer, "")
        XCTAssertEqual(item.condition, "")
        XCTAssertEqual(item.unit, "")
        XCTAssertEqual(item.photoSource, "box_01.jpg")
        XCTAssertEqual(item.sfSymbol, "wave.3.backward")
        XCTAssertEqual(item.referenceLink, "https://example.org/a")
        XCTAssertEqual(item.extraFields["Bilddatei"], "fehlt.png")
    }

    @MainActor
    func testImageFallbackIgnoresZeroPaddingAndKeepsTheSourceFileName() throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let images = folder.appendingPathComponent("bilder", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        let first = images.appendingPathComponent("pos_01_widerstand.png")
        let second = images.appendingPathComponent("pos_002.png")
        for file in [first, second] { try Data([1]).write(to: file) }
        let previous = ImageStore.folder
        ImageStore.folder = folder
        defer { ImageStore.folder = previous }
        let table = try XCTUnwrap(table("Pos;Name\n1;A\n2;B\n"))
        let inventory = SourceInventory(name: "Test", tables: [table], images: [first, second])
        let mapping = StashShelf.suggest(table, in: inventory, packs: [])
        _ = try XCTUnwrap(SourceImportStore.write(inventory, table: table, mapping: mapping, into: context))
        let items = try context.fetch(FetchDescriptor<Item>()).sorted { $0.position < $1.position }
        XCTAssertEqual(items.map(\.imageFile), ["pos_01_widerstand.png", "pos_002.png"])
    }

    @MainActor
    func testAPackProfileCoveringTheColumnsIsAppliedAsSure() throws {
        let root = try scratchFolder()
        let pack = root.appendingPathComponent("mein-pack", isDirectory: true)
        try FileManager.default.createDirectory(at: pack, withIntermediateDirectories: true)
        try Data(#"{"name":"mein-pack","version":1,"quellprofil":{"spalten":{"Spalte A":"title","Spalte B":"quantity","Spalte C":"place","Spalte D":"extra"}}}"#.utf8)
            .write(to: pack.appendingPathComponent("pack.json"))
        let packs = PackStore.load(root: root)
        XCTAssertEqual(packs.map(\.name), ["mein-pack"])
        let table = try XCTUnwrap(table("Spalte A;Spalte B;Spalte C;Spalte D\nx;1;y;z\n"))
        let mapping = StashShelf.suggest(table, in: SourceInventory(name: "Test"), packs: packs)
        XCTAssertEqual(mapping.pack, "mein-pack")
        XCTAssertEqual(mapping.columns.map(\.role), [.title, .quantity, .place, .extra])
        XCTAssertTrue(mapping.columns.dropLast().allSatisfy { $0.certainty == .sure })
    }

    func testSameTableAsCSVAndJSONCountsOnceAndPrefersTheCSV() throws {
        let folder = try scratchFolder()
        try Data("Pos;Name\n1;A\n".utf8).write(to: folder.appendingPathComponent("daten.csv"))
        try Data(#"[{"Pos":"1","Name":"A"}]"#.utf8).write(to: folder.appendingPathComponent("daten.json"))
        let inventory = try SourceEngine.read([folder], scratch: try scratchFolder())
        XCTAssertEqual(inventory.tables.map(\.name), ["daten.csv"])
        XCTAssertEqual(inventory.duplicates, ["daten.json": "daten.csv"])
    }

    func testUnknownHeadersGetRolesSuggestedAndPlainNumbersStayExtra() throws {
        let table = try XCTUnwrap(table("Bezeichnung;Anzahl;Lager;Foto;Rest\nWiderstand 10k;5;Regal 1;a.jpg;1\nKondensator;7;Regal 2;b.jpg;2\n"))
        let images = [URL(fileURLWithPath: "/x/a.jpg"), URL(fileURLWithPath: "/x/b.jpg")]
        let roles = Dictionary(uniqueKeysWithValues: SourceEngine.suggest(table, images: images).map { ($0.name, $0.role) })
        XCTAssertEqual(roles["Bezeichnung"], .title)
        XCTAssertEqual(roles["Anzahl"], .quantity)
        XCTAssertEqual(roles["Lager"], .place)
        XCTAssertEqual(roles["Foto"], .image)
        XCTAssertEqual(roles["Rest"], .extra)
    }

    @MainActor
    func testImportKeepsExistingItemsAndNumbersNewRowsAfterTheMaximum() throws {
        let schema = Schema([Item.self, Relation.self, StockEntry.self, Attachment.self, BomLine.self,
                             Basket.self, BasketLine.self, Checkout.self, CheckoutLine.self,
                             Project.self, ProjectLine.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = container.mainContext
        for position in [3, 10] {
            let item = Item(position: position)
            item.name = "Alt \(position)"
            item.quantity = position
            context.insert(item)
        }
        try context.save()
        let table = try XCTUnwrap(table("Name;Menge;Bemerkung\nNeu A;2;rot\nNeu B;4;blau\n"))
        let mapping = StashShelf.suggest(table, in: SourceInventory(name: "Test"))
        let result = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Test", tables: [table]), table: table, mapping: mapping, into: context))
        XCTAssertEqual(result.entries, 2)
        let items = try context.fetch(FetchDescriptor<Item>()).sorted { $0.position < $1.position }
        XCTAssertEqual(items.map(\.position), [3, 10, 11, 12])
        XCTAssertEqual(items.prefix(2).map(\.name), ["Alt 3", "Alt 10"])
        XCTAssertEqual(items.prefix(2).map(\.quantity), [3, 10])
        XCTAssertEqual(items[2].name, "Neu A")
        XCTAssertEqual(items[2].quantity, 2)
        XCTAssertEqual(items[2].extraFields["Bemerkung"], "rot")
    }

    @MainActor
    func testNumbersKeepUnitsEstimatesAndNeverTrap() {
        XCTAssertEqual(NumberText.leading("12 V")?.value, 12)
        XCTAssertEqual(NumberText.leading("5,08 mm")?.value, 5.08)
        XCTAssertEqual(NumberText.leading("1.234,5")?.value, 1234.5)
        XCTAssertEqual(NumberText.leading("ca. 16")?.estimate, true)
        XCTAssertEqual(NumberText.leading("~3")?.value, 3)
        XCTAssertNil(NumberText.leading("inf"))
        XCTAssertNil(NumberText.leading("nan"))
        XCTAssertNil(NumberText.count(1e30))
        let item = Item(position: 1)
        XCTAssertTrue(SourceImportStore.apply(.quantity, "viele", to: item))
        XCTAssertEqual(item.quantity, 1)
        XCTAssertFalse(SourceImportStore.apply(.quantity, "ca. 16", to: item))
        XCTAssertEqual(item.quantity, 16)
        XCTAssertFalse(item.isQuantityConfirmed)
        XCTAssertFalse(SourceImportStore.apply(.minimum, "-2", to: item))
        XCTAssertEqual(item.minQuantity, 0)
        XCTAssertFalse(SourceImportStore.apply(.voltage, "12 V", to: item))
        XCTAssertEqual(item.voltageV, 12)
        XCTAssertTrue(SourceImportStore.apply(.voltage, "inf", to: item))
        XCTAssertNil(item.voltageV)
    }

    @MainActor
    func testRelationsFollowTheAssignedPositionsAndNeedANumberColumn() throws {
        let rows = [["Pos_A": "12", "Beziehung": "braucht", "Pos_B": "40"], ["Pos_A": "12", "Beziehung": "braucht", "Pos_B": "99"]]
        let moved = SourceImportStore.translated(rows, [12: 1, 40: 2])
        XCTAssertEqual(moved.count, 1)
        XCTAssertEqual(moved.first?["Pos_A"], "1")
        XCTAssertEqual(moved.first?["Pos_B"], "2")
    }

    func testUTF16TextIsDecodedAndTabQuotingWorks() throws {
        var data = Data([0xFF, 0xFE])
        data.append("Name\tMenge\n\"Zwei\nZeilen\"\t3\n".data(using: .utf16LittleEndian)!)
        let folder = try scratchFolder()
        let file = folder.appendingPathComponent("u.txt")
        try data.write(to: file)
        let table = try XCTUnwrap(SourceEngine.table(file))
        XCTAssertEqual(table.columns, ["Name", "Menge"])
        XCTAssertEqual(table.rows.first?["Name"], "Zwei\nZeilen")
        XCTAssertEqual(table.rows.first?["Menge"], "3")
    }

    private func storedZip(_ files: [(String, String)]) -> Data {
        func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] { withUnsafeBytes(of: value.littleEndian) { Array($0) } }
        var body = Data()
        var central = Data()
        for (name, text) in files {
            let content = Data(text.utf8)
            let nameBytes = Array(name.utf8)
            let crc = CRC32.checksum(content)
            let offset = UInt32(body.count)
            body += le(UInt32(0x04034b50)) + le(UInt16(20)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0))
            body += le(crc) + le(UInt32(content.count)) + le(UInt32(content.count)) + le(UInt16(nameBytes.count)) + le(UInt16(0))
            body += nameBytes
            body += content
            central += le(UInt32(0x02014b50)) + le(UInt16(20)) + le(UInt16(20)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0))
            central += le(crc) + le(UInt32(content.count)) + le(UInt32(content.count)) + le(UInt16(nameBytes.count))
            central += le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt32(0)) + le(offset)
            central += nameBytes
        }
        var end = Data()
        end += le(UInt32(0x06054b50)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(files.count)) + le(UInt16(files.count))
        end += le(UInt32(central.count)) + le(UInt32(body.count)) + le(UInt16(0))
        return body + central + end
    }

    func testZipEntriesOutsideTheScratchFolderAreSkipped() throws {
        let root = try scratchFolder()
        let scratch = root.appendingPathComponent("scratch", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let archive = root.appendingPathComponent("quelle.zip")
        try storedZip([("../evil.csv", "Name\nX\n"), ("/abs.csv", "Name\nY\n"), ("gut.csv", "Name\nZ\n")]).write(to: archive)
        let inventory = try SourceEngine.read([archive], scratch: scratch)
        XCTAssertEqual(inventory.tables.count, 1)
        XCTAssertEqual(inventory.tables.first?.rows.first?["Name"], "Z")
        XCTAssertEqual(inventory.skipped, 2)
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: root.path)), ["scratch", "quelle.zip"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: "/abs.csv"))
    }

    func testGroupsFollowTheItemsOfTheDataset() {
        func item(_ position: Int, _ group: String) -> Item {
            let item = Item(position: position)
            item.mainCategory = group
            return item
        }
        let items = [item(1, "Seifen"), item(2, "Teppiche"), item(3, "Seifen"), item(4, ""), item(5, "Teppiche 10")]
        XCTAssertEqual(DatasetShape.groups(of: items), ["Seifen", "Teppiche", "Teppiche 10"])
        XCTAssertTrue(DatasetShape.hasUngrouped(items))
        XCTAssertFalse(DatasetShape.hasElectrical(items))
        items[0].voltageV = 12
        XCTAssertTrue(DatasetShape.hasElectrical(items))
    }
}
