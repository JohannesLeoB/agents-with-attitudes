@testable import Stash
import CoreGraphics
import SQLite3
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
        let profile = StashSpace.folders(for: other, in: root).profile
        try FileManager.default.createDirectory(at: profile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: profile)
        let sync = StashSpace.sync(for: other, in: root)
        try FileManager.default.createDirectory(at: sync, withIntermediateDirectories: true)
        try Data("c".utf8).write(to: sync.appendingPathComponent("stand.json"))
        DatasetStore.shelve(other, in: root)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(other.store).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: profile.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: sync.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(StashDataset.first.store).path))
        let aside = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Entfernt").path)
        XCTAssertEqual(aside.count, 1)
        let shelf = root.appendingPathComponent("Entfernt").appendingPathComponent(aside[0])
        let moved = try FileManager.default.contentsOfDirectory(atPath: shelf.path)
        XCTAssertEqual(Set(moved), [other.store, other.images, "Profile", "Abgleich"])
        XCTAssertEqual(try Data(contentsOf: shelf.appendingPathComponent("Profile/\(other.id).json")), Data("{}".utf8))
        XCTAssertEqual(try Data(contentsOf: shelf.appendingPathComponent("Abgleich/\(other.id)/stand.json")), Data("c".utf8))
    }

    func testTheDIYSpaceKeepsEveryStoredPathAndKey() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DIYStash", isDirectory: true).standardizedFileURL.path
        let space = StashSpace.diy
        let folders = space.folders(for: space.first)
        XCTAssertEqual(space.root.standardizedFileURL.path, base)
        XCTAssertEqual(space.first, StashDataset.first)
        XCTAssertEqual(space.currentKey, "stash.dataset.current")
        XCTAssertEqual(DatasetStore.live(space).url.standardizedFileURL.path, base + "/datasets.json")
        XCTAssertEqual(DatasetStore.live(space).first, StashDataset.first)
        XCTAssertEqual(space.store(for: space.first).standardizedFileURL.path, base + "/DIYStash.store")
        XCTAssertEqual(folders.images.standardizedFileURL.path, base + "/Images")
        XCTAssertEqual(folders.attachments.standardizedFileURL.path, base + "/Attachments")
        XCTAssertEqual(folders.profile.standardizedFileURL.path, base + "/Profile/main.json")
        XCTAssertEqual(space.diagnostics.standardizedFileURL.path, base + "/Diagnostics/journal.jsonl")
        XCTAssertTrue(space.isDIY)
    }

    func testABrokenEntryKeepsTheOthersAndTheFileIsBackedUpBeforeTheNextWrite() throws {
        let store = temporaryStore()
        let text = #"[{"id":"main","name":"Werkstatt","mark":"WS","store":"anders.store"},{"id":"a1","name":"Muster","mark":"M","store":"Datensatz-a1.store"},{"id":"b2","name":"Kaputt"},7]"#
        try Data(text.utf8).write(to: store.url)
        let loaded = store.load()
        XCTAssertEqual(loaded.map(\.id), ["main", "a1"])
        XCTAssertEqual(loaded.first?.name, "Werkstatt")
        XCTAssertEqual(loaded.first?.mark, "WS")
        XCTAssertEqual(loaded.first?.store, StashDataset.first.store)
        store.save(loaded)
        let folder = store.url.deletingLastPathComponent()
        let aside = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("datasets.json.kaputt-") }
        XCTAssertEqual(aside.count, 1)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(aside[0])), Data(text.utf8))
        XCTAssertEqual(store.load(), loaded)
        store.save(loaded)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("datasets.json.kaputt-") }.count, 1)
    }

    func testAnUnreadableFileIsBackedUpAndNeverSilentlyReplaced() throws {
        let store = temporaryStore()
        try Data("{ kaputt".utf8).write(to: store.url)
        XCTAssertEqual(store.load(), [StashDataset.first])
        store.save([StashDataset.first])
        let folder = store.url.deletingLastPathComponent()
        let aside = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("datasets.json.kaputt-") }
        XCTAssertEqual(aside.count, 1)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(aside[0])), Data("{ kaputt".utf8))
    }

    func testReviewCountsOnlyUnsecuredQuantitiesAndLowConfidence() {
        let imported = Item(position: 1)
        imported.clearDefaults()
        let estimated = Item(position: 2)
        estimated.quantityConfirmed = "Nein (geschätzt)"
        let unsure = Item(position: 3)
        unsure.confidence = "niedrig"
        let both = Item(position: 4)
        both.quantityConfirmed = "Nein"
        both.confidence = "niedrig"
        let sure = Item(position: 5)
        XCTAssertEqual(imported.quantityConfirmed, "")
        XCTAssertEqual(SignalEngine.review([imported]), 0)
        XCTAssertEqual(SignalEngine.review([imported, estimated, unsure, both, sure]), 3)
    }

    func testSignalsSurviveAWriteAndARead() throws {
        let folder = try scratchFolder()
        let store = SignalStore(url: folder.appendingPathComponent("signals.json"))
        XCTAssertEqual(store.load(), [:])
        let signals = ["main": DatasetSignal(review: 3), "a1": DatasetSignal(failure: "Speichern fehlgeschlagen")]
        store.save(signals)
        XCTAssertEqual(store.load(), signals)
        XCTAssertTrue(signals.values.allSatisfy(\.alert))
        XCTAssertFalse(DatasetSignal().alert)
        let text = try String(contentsOf: store.url, encoding: .utf8)
        XCTAssertFalse(text.contains("alert"))
        try Data(#"{"main":{"review":2},"x":"kaputt"}"#.utf8).write(to: store.url)
        XCTAssertEqual(store.load(), ["main": DatasetSignal(review: 2)])
    }

    @MainActor
    func testAnAreaKeepsEverythingUnderItsRootAndCarriesItsSignals() throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-0a1b2c3d", title: "Teppichlager", mark: "TL", in: folder)
        XCTAssertEqual(space.root, folder.appendingPathComponent("stash-0a1b2c3d", isDirectory: true))
        XCTAssertEqual(space.first.id, "first")
        XCTAssertEqual(space.first.store, "Stash.store")
        XCTAssertEqual(space.currentKey, "stash.dataset.current.stash-0a1b2c3d")
        XCTAssertFalse(space.isDIY)
        let shelf = try StashShelf(space: space, defaults: defaults)
        XCTAssertEqual(shelf.datasets, [space.first])
        XCTAssertEqual(shelf.first.root, space.root)
        let made = try XCTUnwrap(shelf.create(name: "Muster"))
        XCTAssertEqual(defaults.string(forKey: space.currentKey), made.id)
        let root = space.root.standardizedFileURL.path
        for path in ["datasets.json", "Stash.store", made.store] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: space.root.appendingPathComponent(path).path), path)
        }
        let folders = shelf.folders(for: made)
        for url in [folders.images, folders.attachments, folders.profile, shelf.current.supportDirectory, space.diagnostics] {
            XCTAssertTrue(url.standardizedFileURL.path.hasPrefix(root), url.path)
        }
        shelf.current.app.review = 2
        XCTAssertTrue(shelf.alerting(made.id))
        XCTAssertEqual(shelf.hint(made.id), "2 zu prüfen")
        XCTAssertEqual(shelf.alerts, 1)
        shelf.choose(space.first.id)
        shelf.current.app.failure = "Speichern fehlgeschlagen"
        XCTAssertEqual(shelf.alerts, 2)
        XCTAssertEqual(SignalStore(url: space.signalsFile).load()[space.first.id]?.failure, "Speichern fehlgeschlagen")
        shelf.choose(made.id)
        shelf.choose(space.first.id)
        XCTAssertFalse(shelf.alerting(space.first.id))
        XCTAssertEqual(SignalStore(url: space.signalsFile).load(), [made.id: DatasetSignal(review: 2)])
        XCTAssertEqual(DatasetStore.live(space).load().map(\.id), [space.first.id, made.id])
        shelf.remove(made.id)
        XCTAssertEqual(shelf.datasets, [space.first])
        XCTAssertFalse(shelf.alerting(made.id))
        XCTAssertFalse(FileManager.default.fileExists(atPath: space.root.appendingPathComponent(made.store).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: space.root.appendingPathComponent("Entfernt").path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["stash-0a1b2c3d"])
        XCTAssertTrue(StashShelf.shelve(space))
        XCTAssertFalse(FileManager.default.fileExists(atPath: space.root.path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("Entfernt").path).count, 1)
    }

    @MainActor
    func testFillingAnEmptyAreaReadsIntoItsFirstDatasetAndLaterSourcesBecomeNewDatasets() throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-9f8e7d6c", title: "Seifen", mark: "S", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults)
        let table = try XCTUnwrap(table("Pos;Name\n1;Lavendel\n2;Rose\n"))
        let inventory = SourceInventory(name: "Seifenkiste", tables: [table])
        let mapping = StashShelf.suggest(table, in: inventory, packs: [])
        let filled = try XCTUnwrap(shelf.fill(from: inventory, table: table, mapping: mapping))
        XCTAssertEqual(filled.entries, 2)
        XCTAssertEqual(shelf.datasets.map(\.id), [space.first.id])
        XCTAssertEqual(try shelf.first.context.fetchCount(FetchDescriptor<Item>()), 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: shelf.folders(for: space.first).profile.path))
        _ = try XCTUnwrap(shelf.fill(from: inventory, table: table, mapping: mapping))
        XCTAssertEqual(shelf.datasets.count, 2)
        XCTAssertEqual(shelf.datasets.last?.name, "Seifenkiste")
        XCTAssertEqual(try shelf.first.context.fetchCount(FetchDescriptor<Item>()), 2)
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
        let table = try XCTUnwrap(table("Pos;Name\n1;A\n2;B\n"))
        let inventory = SourceInventory(name: "Test", tables: [table], images: [first, second])
        let mapping = StashShelf.suggest(table, in: inventory, packs: [])
        _ = try XCTUnwrap(SourceImportStore.write(inventory, table: table, mapping: mapping, into: context, images: folder))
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

    func testTheClosestSlotHoldsUntilTheNeighbourIsClearlyCloserAndRowsWinOverSlots() {
        let reach = DragReach(targetEnter: 6, targetExit: 26, slotEnter: 140, slotExit: 170, stickiness: 28)
        let slots = [(slot: 0, anchor: CGPoint(x: 0, y: 0)), (slot: 1, anchor: CGPoint(x: 100, y: 0))]
        let rows = [(target: "a", frame: CGRect(x: 0, y: 300, width: 100, height: 36)),
                    (target: "b", frame: CGRect(x: 0, y: 338, width: 100, height: 36))]
        func pick(_ center: CGPoint, pointer: CGPoint = CGPoint(x: 500, y: 0), _ previous: DragChoice<String>) -> DragChoice<String> {
            DragModel.choose(pointer: pointer, center: center, slots: slots, targets: rows, previous: previous, reach: reach)
        }
        XCTAssertEqual(pick(CGPoint(x: 60, y: 0), .far), .slot(1))
        XCTAssertEqual(pick(CGPoint(x: 60, y: 0), .slot(0)), .slot(0))
        XCTAssertEqual(pick(CGPoint(x: 75, y: 0), .slot(0)), .slot(1))
        XCTAssertEqual(pick(CGPoint(x: 0, y: 150), .far), .far)
        XCTAssertEqual(pick(CGPoint(x: 0, y: 150), .slot(0)), .slot(0))
        XCTAssertEqual(pick(CGPoint(x: 0, y: 180), .slot(0)), .far)
        XCTAssertEqual(pick(.zero, pointer: CGPoint(x: 50, y: 310), .slot(0)), .target("a"))
        XCTAssertEqual(pick(.zero, pointer: CGPoint(x: 50, y: 337), .target("a")), .target("a"))
        XCTAssertEqual(pick(.zero, pointer: CGPoint(x: 50, y: 340), .target("a")), .target("b"))
        XCTAssertEqual(pick(CGPoint(x: 900, y: 900), pointer: CGPoint(x: 50, y: 390), .target("b")), .target("b"))
        XCTAssertEqual(pick(CGPoint(x: 900, y: 900), pointer: CGPoint(x: 50, y: 390), .far), .far)
    }

    @MainActor
    func testArrangingAFilteredViewKeepsTheOthersInPlaceSurvivesReopeningAndUndoes() throws {
        let url = try scratchFolder().appendingPathComponent("order.store")
        let schema = Schema([Item.self])
        func open() throws -> ModelContainer {
            try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        }
        func fetched(_ context: ModelContext) throws -> [Item] {
            try context.fetch(FetchDescriptor<Item>()).sorted { SortOption.custom.areInIncreasingOrder($0, $1) }
        }
        do {
            let container = try open()
            let context = container.mainContext
            for position in 1...6 {
                let item = Item(position: position)
                item.mainCategory = position.isMultiple(of: 2) ? "B" : "A"
                context.insert(item)
            }
            try context.save()
            let items = try context.fetch(FetchDescriptor<Item>())
            let shown = SearchEngine.visibleItems(items, filter: .category("A"), query: "", sort: .position).map(\.position)
            XCTAssertEqual(shown, [1, 3, 5])
            XCTAssertNotNil(CustomOrderEngine.arrange(DragModel.moving(5, in: shown, to: 0), all: items, seenAs: .position, context: context))
        }
        let container = try open()
        let context = container.mainContext
        let items = try fetched(context)
        XCTAssertEqual(items.map(\.position), [5, 2, 1, 4, 3, 6])
        XCTAssertEqual(items.map(\.customRank), [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(SearchEngine.visibleItems(items, filter: .category("A"), query: "", sort: .custom).map(\.position), [5, 1, 3])
        let fresh = Item(position: 7)
        context.insert(fresh)
        XCTAssertEqual(try fetched(context).last?.position, 7)
        context.delete(fresh)
        let again = CustomOrderEngine.arrange([2, 5, 4], all: items, seenAs: .custom, context: context)
        XCTAssertEqual(try fetched(context).map(\.position), [2, 5, 1, 4, 3, 6])
        again?()
        XCTAssertEqual(try fetched(context).map(\.position), [5, 2, 1, 4, 3, 6])
    }

    @MainActor
    func testEachReorderReplacesTheUndoAndItsUndoTouchesOnlyWhatItMovedAndSkipsDeletedItems() throws {
        let schema = Schema([Item.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = container.mainContext
        for position in 1...4 { context.insert(Item(position: position)) }
        try context.save()
        let items = try context.fetch(FetchDescriptor<Item>()).sorted { $0.position < $1.position }
        let first = try XCTUnwrap(CustomOrderEngine.arrange([4, 1, 2, 3], all: items, seenAs: .position, context: context))
        XCTAssertEqual(items.map(\.customRank), [2, 3, 4, 1])
        let second = try XCTUnwrap(CustomOrderEngine.arrange([1, 4, 2, 3], all: items, seenAs: .custom, context: context))
        XCTAssertEqual(items.map(\.customRank), [1, 3, 4, 2])
        items[2].customRank = 9
        context.delete(items[3])
        try context.save()
        let app = AppState()
        var undone: [String] = []
        app.notify("first") { undone.append("first"); first() }
        app.notify("second") { undone.append("second"); second() }
        app.undoLast()
        XCTAssertEqual(undone, ["second"])
        XCTAssertNil(app.toastUndo)
        XCTAssertEqual(items[0...2].map(\.customRank), [2, 3, 9])
        XCTAssertEqual(try context.fetch(FetchDescriptor<Item>()).count, 3)
    }

    func testLandingSlotsComeFromTheGridGeometryForEveryIndexAndFollowAReflow() {
        var grid = TileGrid(width: 500, minimum: 160, spacing: 12, itemHeight: 200, count: 1000)
        let none = [(target: String, frame: CGRect)]()
        XCTAssertEqual(grid.columns, 2)
        XCTAssertEqual(grid.frame(of: 3), CGRect(x: 256, y: 212, width: 244, height: 200))
        XCTAssertNil(grid.frame(of: 1000))
        let deep = CGPoint(x: 378, y: 400 * 212 + 100)
        let near = grid.slots(near: deep, within: 170)
        XCTAssertFalse(near.contains { $0.slot == 0 })
        XCTAssertEqual(DragModel.choose(pointer: .zero, center: deep, slots: near, targets: none, previous: .far), .slot(801))
        grid.width = 700
        XCTAssertEqual(grid.columns, 4)
        let moved = CGPoint(x: 261, y: 200 * 212 + 100)
        XCTAssertEqual(DragModel.choose(pointer: .zero, center: moved, slots: grid.slots(near: moved, within: 170), targets: none, previous: .far), .slot(801))
        XCTAssertTrue(grid.slots(near: deep, within: 170).isEmpty)
        let viewport = CGRect(x: 0, y: 0, width: 400, height: 600)
        XCTAssertEqual(DragModel.edgeScrollSpeed(at: CGPoint(x: 200, y: 300), in: viewport, band: 56, top: 1400), 0)
        XCTAssertEqual(DragModel.edgeScrollSpeed(at: CGPoint(x: 200, y: 28), in: viewport, band: 56, top: 1400), -350)
        XCTAssertEqual(DragModel.edgeScrollSpeed(at: CGPoint(x: 200, y: -10), in: viewport, band: 56, top: 1400), -1400)
        XCTAssertEqual(DragModel.edgeScrollSpeed(at: CGPoint(x: 200, y: 600), in: viewport, band: 56, top: 1400), 1400)
        XCTAssertEqual(DragModel.edgeScrollSpeed(at: CGPoint(x: 500, y: 0), in: viewport, band: 56, top: 1400), 0)
    }

    @MainActor
    func testAStoreWrittenBeforeTheCustomOrderOpensWithEveryItemAndNoRank() throws {
        let url = try scratchFolder().appendingPathComponent("earlier.store")
        do {
            let schema = Schema([EarlierShape.Item.self])
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            for position in [4, 9] {
                let item = EarlierShape.Item(position: position)
                item.name = "Alt \(position)"
                item.quantity = position * 10
                item.targetQuantity = position
                container.mainContext.insert(item)
            }
            try container.mainContext.save()
        }
        let schema = Schema([Item.self, Relation.self, StockEntry.self, Attachment.self, BomLine.self,
                             Basket.self, BasketLine.self, Checkout.self, CheckoutLine.self,
                             Project.self, ProjectLine.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let items = try container.mainContext.fetch(FetchDescriptor<Item>()).sorted { $0.position < $1.position }
        XCTAssertEqual(items.map(\.position), [4, 9])
        XCTAssertEqual(items.map(\.name), ["Alt 4", "Alt 9"])
        XCTAssertEqual(items.map(\.quantity), [40, 90])
        XCTAssertEqual(items.map(\.targetQuantity), [4, 9])
        XCTAssertEqual(items.map(\.customRank), [0, 0])
        items[1].customRank = 1
        try container.mainContext.save()
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<Item>()).sorted { SortOption.custom.areInIncreasingOrder($0, $1) }.map(\.position), [9, 4])
    }

    private func sheet(_ columns: [String], keys: [String: String], rows: [(String, [String])], hints: [String: SourceRole] = [:]) -> SourceTable {
        SourceTable(name: "Lagerliste", columns: columns, rows: rows.map { Dictionary(uniqueKeysWithValues: zip(columns, $0.1)) },
                    keys: rows.map(\.0), columnKeys: keys, hints: hints)
    }

    @MainActor
    private func state(_ context: ModelContext) throws -> [String] {
        try context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.position)])).map { item in
            ([String(item.position)] + item.exportValues + [item.extraFieldsJSON, item.originJSON, item.sourceKey, item.statusRaw,
                                                             item.extraImages, String(item.minQuantity)]).joined(separator: "|")
        }
    }

    @MainActor
    private func item(_ key: String, in context: ModelContext) throws -> Item {
        try XCTUnwrap(try context.fetch(FetchDescriptor<Item>()).first { $0.sourceKey == key })
    }

    func testDatasetsWithoutALinkReadAsBeforeAndALinkTravelsThereAndBackWithoutDates() throws {
        let store = temporaryStore()
        let other = StashDataset(id: "a1", name: "Lagerliste", mark: "L", store: "Datensatz-a1.store")
        store.save([.first, other])
        XCTAssertFalse(try String(contentsOf: store.url, encoding: .utf8).contains("link"))
        XCTAssertEqual(store.load(), [.first, other])
        let legacy = #"[{"id":"main","name":"DIY Stash","mark":"DS","store":"DIYStash.store"},{"id":"a1","name":"Lagerliste","mark":"L","store":"Datensatz-a1.store"}]"#
        try Data(legacy.utf8).write(to: store.url)
        XCTAssertEqual(store.load(), [.first, other])
        var linked = other
        linked.link = DatasetLink(kind: "airtable", inlet: "inlet-1", space: "appX", spaceName: "Artikel", table: "tblY", tableName: "Lagerliste",
                                  view: "viwZ", cadence: 900, autoApply: true)
        var anchor = StashDataset.first
        anchor.link = DatasetLink(kind: "airtable", inlet: "inlet-1", space: "appX", spaceName: "Artikel", table: "tblA", tableName: "Anker")
        store.save([anchor, linked])
        XCTAssertEqual(store.load(), [anchor, linked])
        let text = try String(contentsOf: store.url, encoding: .utf8)
        XCTAssertFalse(text.contains("lastPull"))
        XCTAssertFalse(text.contains("cursor"))
        XCTAssertEqual(store.load().first?.store, StashDataset.first.store)
    }

    @MainActor
    func testThePlanFindsNewChangedConflictsGoneAndFollowsARenamedColumn() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let first = sheet(["Name", "Menge", "Ort"], keys: ["Name": "fldA", "Menge": "fldB", "Ort": "fldC"],
                          rows: [("rec1", ["Schraube", "10", "Regal 1"]), ("rec2", ["Mutter", "5", "Regal 2"]), ("rec3", ["Scheibe", "7", "Regal 3"])])
        let mapping = StashShelf.suggest(first, in: SourceInventory(name: "Lagerliste", tables: [first]), packs: [])
        XCTAssertEqual(mapping.columns.map(\.key), ["fldA", "fldB", "fldC"])
        let stamp = OriginStamp(src: "airtable/appX/tblY", at: Date(timeIntervalSince1970: 1_800_000_000))
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [first]), table: first, mapping: mapping,
                                                  into: context, origin: stamp))
        XCTAssertFalse(try item("rec2", in: context).originJSON.isEmpty)
        try item("rec2", in: context).container = "Kiste 9"
        let second = sheet(["Bezeichnung", "Menge", "Ort"], keys: ["Bezeichnung": "fldA", "Menge": "fldB", "Ort": "fldC"],
                           rows: [("rec1", ["Schraube M3", "12", "Regal 1"]), ("rec2", ["Mutter", "5", "Regal 2"]), ("rec4", ["Feder", "3", "Regal 4"])])
        let items = try context.fetch(FetchDescriptor<Item>())
        let plan = await SyncPlanEngine.plan(SourcePull(table: second, complete: true), mapping: mapping, items: items)
        XCTAssertEqual(plan.added.map(\.key), ["rec4"])
        XCTAssertEqual(plan.added.first?.title, "Feder")
        XCTAssertEqual(plan.renamed, [SyncPlan.ColumnRename(from: "Name", to: "Bezeichnung")])
        let screw = try item("rec1", in: context).position
        let nut = try item("rec2", in: context).position
        XCTAssertEqual(Set(plan.changes.filter { $0.position == screw }.map(\.column)), ["Bezeichnung", "Menge"])
        XCTAssertTrue(plan.changes.filter { $0.position == screw }.allSatisfy { !$0.conflict })
        XCTAssertEqual(plan.conflicts.map(\.position), [nut])
        XCTAssertEqual(plan.conflicts.first?.column, "Ort")
        XCTAssertEqual(plan.conflicts.first?.local, "Kiste 9")
        XCTAssertEqual(plan.conflicts.first?.incoming, "Regal 2")
        XCTAssertEqual(plan.gone.map(\.key), ["rec3"])
        XCTAssertFalse(plan.isSafe)
        XCTAssertEqual(plan.summary, SyncSummary(added: 1, changed: 1, conflicts: 1, gone: 1, columns: 1))
        let partial = await SyncPlanEngine.plan(SourcePull(table: second, complete: false), mapping: mapping, items: items)
        XCTAssertTrue(partial.gone.isEmpty)
    }

    @MainActor
    func testApplyingTakesTheSourceKeepsChosenLocalValuesBooksStockAndUndoRestoresExactly() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let link = DatasetLink(kind: "airtable", inlet: "i", space: "appX", spaceName: "Artikel", table: "tblY", tableName: "Lagerliste")
        let first = sheet(["Name", "Menge", "Ort"], keys: ["Name": "fldA", "Menge": "fldB", "Ort": "fldC"],
                          rows: [("rec1", ["Schraube", "10", "Regal 1"]), ("rec2", ["Mutter", "5", "Regal 2"]), ("rec3", ["Scheibe", "7", "Regal 3"])])
        let mapping = StashShelf.suggest(first, in: SourceInventory(name: "Lagerliste", tables: [first]), packs: [])
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [first]), table: first, mapping: mapping,
                                                  into: context, origin: OriginStamp(src: link.source, at: Date())))
        try item("rec2", in: context).container = "Kiste 9"
        try context.save()
        let before = try state(context)
        let second = sheet(["Bezeichnung", "Menge", "Ort"], keys: ["Bezeichnung": "fldA", "Menge": "fldB", "Ort": "fldC"],
                           rows: [("rec1", ["Schraube M3", "12", "Regal 1"]), ("rec2", ["Mutter", "5", "Regal 2"]), ("rec4", ["Feder", "3", "Regal 4"])])
        let pull = SourcePull(table: second, complete: true)
        let plan = await SyncPlanEngine.plan(pull, mapping: mapping, items: try context.fetch(FetchDescriptor<Item>()))
        let conflict = try XCTUnwrap(plan.conflicts.first)
        let receipt = try XCTUnwrap(SourceSyncStore.apply(plan, choices: SyncChoices(keepLocal: [conflict.id], archiveGone: true), link: link,
                                                          images: folder.appendingPathComponent("Images"),
                                                          attachments: folder.appendingPathComponent("Attachments"),
                                                          folder: folder.appendingPathComponent("Abgleich"), files: [:], context: context))
        XCTAssertTrue(FileManager.default.fileExists(atPath: receipt.file.path))
        let screw = try item("rec1", in: context)
        XCTAssertEqual(screw.name, "Schraube M3")
        XCTAssertEqual(screw.quantity, 12)
        let entries = try context.fetch(FetchDescriptor<StockEntry>())
        XCTAssertEqual(entries.map(\.who), ["Abgleich"])
        XCTAssertEqual(entries.first?.delta, 2)
        XCTAssertEqual(try item("rec2", in: context).container, "Kiste 9")
        XCTAssertEqual(OriginEngine.decode(try item("rec2", in: context).originJSON)?.kept, ["Ort"])
        XCTAssertEqual(try item("rec3", in: context).status, .archived)
        XCTAssertEqual(try item("rec4", in: context).name, "Feder")
        XCTAssertEqual(OriginEngine.decode(try item("rec4", in: context).originJSON)?.rec, "rec4")
        let again = await SyncPlanEngine.plan(pull, mapping: plan.mapping, items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertTrue(again.isEmpty, "\(again.summary)")
        XCTAssertEqual(SourceSyncStore.undo(receipt.file, context: context)?.kept, [])
        for undone in try context.fetch(FetchDescriptor<Item>()) {
            let origin = try XCTUnwrap(OriginEngine.decode(undone.originJSON))
            XCTAssertNotNil(origin.values["Bezeichnung"])
            undone.originJSON = OriginEngine.encode(OriginEngine.renamed(origin, [SyncPlan.ColumnRename(from: "Bezeichnung", to: "Name")]))
        }
        XCTAssertEqual(try state(context), before)
        XCTAssertTrue(SourceSyncStore.snapshots(in: folder.appendingPathComponent("Abgleich")).isEmpty)
    }

    @MainActor
    func testValuesArriveVerbatimInTheOriginAndRawTextStaysWhereTheRoleCannotHoldIt() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let columns = ["Name", "Menge", "Einheit", "Maße", "Spannung"]
        let table = sheet(columns, keys: [:], rows: [("rec1", ["Kabel", "ca. 16", "Rolle", "0,5 m", "ca. 12 V"])])
        let mapping = StashShelf.suggest(table, in: SourceInventory(name: "Lagerliste", tables: [table]), packs: [])
        XCTAssertEqual(mapping.columns.map(\.role), [.title, .quantity, .unit, .dimensions, .voltage])
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [table]), table: table, mapping: mapping,
                                                  into: context, origin: OriginStamp(src: "airtable/appX/tblY", at: Date())))
        let cable = try item("rec1", in: context)
        let origin = try XCTUnwrap(OriginEngine.decode(cable.originJSON))
        XCTAssertEqual(origin.values, Dictionary(uniqueKeysWithValues: zip(columns, ["Kabel", "ca. 16", "Rolle", "0,5 m", "ca. 12 V"])))
        XCTAssertEqual(origin.rec, "rec1")
        XCTAssertEqual(cable.quantity, 16)
        XCTAssertEqual(cable.quantityConfirmed, "Nein (ca. 16)")
        XCTAssertEqual(cable.unit, "Rolle")
        XCTAssertEqual(cable.dimensionsNote, "0,5 m")
        XCTAssertEqual(cable.voltageV, 12)
        XCTAssertEqual(cable.extraFields, ["Spannung": "ca. 12 V"])
        XCTAssertTrue(OriginEngine.changedLocally(cable, mapping: mapping).isEmpty)
        let plan = await SyncPlanEngine.plan(SourcePull(table: table, complete: true), mapping: mapping, items: [cable])
        XCTAssertTrue(plan.isEmpty, "\(plan.changes)")
        cable.unit = "Meter"
        XCTAssertEqual(OriginEngine.changedLocally(cable, mapping: mapping), ["Einheit"])
    }

    @MainActor
    func testASyncedImageLandsInTheTargetDatasetWhileAnotherIsShownAndUndoReturns() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-11223344", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Bild": "fldB"]
        let first = sheet(["Name", "Bild"], keys: keys, rows: [("rec1", ["Schraube", ""])], hints: ["Bild": .image])
        let inventory = SourceInventory(name: "Lagerliste", tables: [first])
        let mapping = StashShelf.suggest(first, in: inventory, packs: [])
        XCTAssertEqual(mapping.column(for: .image), "Bild")
        _ = try XCTUnwrap(shelf.create(from: inventory, table: first, mapping: mapping, name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        XCTAssertEqual(shelf.link(of: dataset.id), link)
        XCTAssertEqual(DatasetStore.live(space).load().last?.link, link)
        XCTAssertNotNil(shelf.stand(of: dataset.id).lastPull)
        shelf.choose(space.first.id)
        let file = SourceFile(id: "att2", name: "at_att2_foto.jpg", remote: try XCTUnwrap(URL(string: "https://example.org/foto.jpg")), type: "image/jpeg")
        let second = sheet(["Name", "Bild"], keys: keys, rows: [("rec1", ["Schraube", "at_att2_foto.jpg"]), ("rec2", ["Mutter", ""])],
                           hints: ["Bild": .image])
        shelf.sourcePorts = { [FakePort(pull: SourcePull(table: second, files: [file.name: file], complete: true))] }
        await shelf.pull(dataset.id)
        XCTAssertEqual(shelf.status[dataset.id], .ready(SyncSummary(added: 1, changed: 1)))
        XCTAssertTrue(shelf.alerting(dataset.id))
        XCTAssertEqual(shelf.hint(dataset.id), "1 neu, 1 geändert")
        XCTAssertTrue(shelf.apply(dataset.id))
        let images = shelf.folders(for: dataset).images
        XCTAssertTrue(FileManager.default.fileExists(atPath: images.appendingPathComponent(file.name).path))
        let context = try shelf.host(for: dataset.id).context
        XCTAssertEqual(try item("rec1", in: context).imageFile, file.name)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 2)
        XCTAssertTrue(shelf.hint(dataset.id)?.contains("rückgängig") ?? false)
        XCTAssertTrue(shelf.canUndo(dataset.id))
        XCTAssertTrue(shelf.undo(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 1)
        XCTAssertEqual(try item("rec1", in: context).imageFile, "")
        XCTAssertFalse(shelf.alerting(dataset.id))
        shelf.sourcePorts = { [FakePort(failure: .offline)] }
        await shelf.pull(dataset.id)
        guard case .offline = shelf.status[dataset.id] else { return XCTFail("\(String(describing: shelf.status[dataset.id]))") }
        XCTAssertFalse(shelf.alerting(dataset.id))
        XCTAssertTrue(shelf.hint(dataset.id)?.hasPrefix("offline seit") ?? false)
    }

    @MainActor
    func testUndoTakesBackOnlyWhatTheSyncStillHoldsAndKeepsLaterEditsAndHandMadeItems() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let attachments = folder.appendingPathComponent("Attachments")
        let link = DatasetLink(kind: "airtable", inlet: "i", space: "appX", spaceName: "Artikel", table: "tblY", tableName: "Lagerliste")
        let columns = ["Name", "Menge", "Ort", "Parameter", "Datei"]
        let keys = ["Name": "fldA", "Menge": "fldB", "Ort": "fldC", "Parameter": "fldD", "Datei": "fldE"]
        let first = sheet(columns, keys: keys, rows: [("rec1", ["Schraube", "10", "Regal 1", "5V\n", ""]), ("rec2", ["Mutter", "5", "Regal 2", "", ""])])
        var mapping = StashShelf.suggest(first, in: SourceInventory(name: "Lagerliste", tables: [first]), packs: [])
        for index in mapping.columns.indices where mapping.columns[index].name == "Parameter" { mapping.columns[index].role = .electrical }
        for index in mapping.columns.indices where mapping.columns[index].name == "Datei" { mapping.columns[index].role = .extra }
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [first]), table: first, mapping: mapping,
                                                  into: context, origin: OriginStamp(src: link.source, at: Date())))
        try FileManager.default.createDirectory(at: attachments, withIntermediateDirectories: true)
        let paper = attachments.appendingPathComponent("at_att1_blatt.pdf")
        try Data([1, 2, 3]).write(to: paper)
        let second = sheet(columns, keys: keys, rows: [("rec1", ["Schraube", "12", "Regal 1", "6V\n", "at_att1_blatt.pdf"]),
                                                       ("rec2", ["Mutter", "7", "Regal 2", "", ""]), ("rec3", ["Feder", "3", "Regal 4", "", ""])])
        let plan = await SyncPlanEngine.plan(SourcePull(table: second, complete: true), mapping: mapping, items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertTrue(plan.conflicts.isEmpty, "\(plan.conflicts)")
        let receipt = try XCTUnwrap(SourceSyncStore.apply(plan, choices: SyncChoices(), link: link, images: folder.appendingPathComponent("Images"),
                                                          attachments: attachments, folder: folder.appendingPathComponent("Abgleich"),
                                                          files: [paper.lastPathComponent: paper], fresh: [paper.lastPathComponent],
                                                          context: context))
        let screw = try item("rec1", in: context)
        XCTAssertEqual(screw.electricalParameters, "6V\n")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 1)
        screw.container = "Kiste 3"
        try item("rec2", in: context).quantity = 4
        let spring = try item("rec3", in: context)
        let reused = spring.position
        context.delete(spring)
        try context.save()
        let own = Item(position: reused)
        own.name = "Eigenes Teil"
        context.insert(own)
        try context.save()
        let undone = try XCTUnwrap(SourceSyncStore.undo(receipt.file, attachments: attachments, context: context))
        XCTAssertEqual(undone.kept, [try item("rec2", in: context).position, reused].sorted())
        XCTAssertEqual(screw.quantity, 10)
        XCTAssertEqual(screw.electricalParameters, "5V\n")
        XCTAssertEqual(screw.container, "Kiste 3")
        XCTAssertNil(screw.extraFields["Datei"])
        XCTAssertEqual(try item("rec2", in: context).quantity, 4)
        XCTAssertEqual(try context.fetch(FetchDescriptor<Item>()).first { $0.position == reused }?.name, "Eigenes Teil")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: attachments.appendingPathComponent(paper.lastPathComponent).path))
    }

    @MainActor
    func testUndoKeepsSyncedItemsTheUserTiedToAProjectOrGaveATargetAndLeavesAnOlderSnapshotAlone() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let link = DatasetLink(kind: "airtable", inlet: "i", space: "appX", spaceName: "Artikel", table: "tblY", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Menge": "fldB"]
        let first = sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "10"])])
        let mapping = StashShelf.suggest(first, in: SourceInventory(name: "Lagerliste", tables: [first]), packs: [])
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [first]), table: first, mapping: mapping,
                                                  into: context, origin: OriginStamp(src: link.source, at: Date())))
        let second = sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "10"]), ("rec2", ["Mutter", "5"]),
                                                                 ("rec3", ["Feder", "3"]), ("rec4", ["Scheibe", "7"]), ("rec5", ["Stift", "2"])])
        func apply() async throws -> SyncReceipt {
            let plan = await SyncPlanEngine.plan(SourcePull(table: second, complete: true), mapping: mapping, items: try context.fetch(FetchDescriptor<Item>()))
            return try XCTUnwrap(SourceSyncStore.apply(plan, choices: SyncChoices(), link: link, images: folder.appendingPathComponent("Images"),
                                                       attachments: folder.appendingPathComponent("Attachments"),
                                                       folder: folder.appendingPathComponent("Abgleich"), files: [:], context: context))
        }
        let receipt = try await apply()
        let planned = try item("rec2", in: context).position
        let targeted = try item("rec3", in: context)
        let part = try item("rec5", in: context).position
        context.insert(ProjectLine(projectUID: UUID(), position: planned, qty: 1))
        context.insert(ProjectLine(projectUID: UUID(), position: 1, qty: 1, assemblyPosition: part))
        targeted.targetQuantity = 50
        try context.save()
        let undone = try XCTUnwrap(SourceSyncStore.undo(receipt.file, context: context))
        XCTAssertEqual(undone.kept, [planned, targeted.position, part].sorted())
        XCTAssertEqual(Set(try context.fetch(FetchDescriptor<Item>()).map(\.sourceKey)), ["rec1", "rec2", "rec3", "rec5"])
        XCTAssertEqual(try item("rec3", in: context).targetQuantity, 50)
        let older = try await apply()
        _ = try item("rec4", in: context)
        var json = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: older.file)) as? [String: Any])
        json["after"] = nil
        json["attached"] = nil
        try JSONSerialization.data(withJSONObject: json).write(to: older.file)
        XCTAssertEqual(SourceSyncStore.undo(older.file, context: context)?.outdated, true)
        _ = try item("rec4", in: context)
        XCTAssertEqual(SourceSyncStore.snapshots(in: folder.appendingPathComponent("Abgleich")).last?.lastPathComponent, older.file.lastPathComponent)
    }

    @MainActor
    func testUndoTakesBackADownloadedDatasheetAndWaitsWhileAPullRuns() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-55667788", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Datei": "fldB"]
        let first = sheet(["Name", "Datei"], keys: keys, rows: [("rec1", ["Schraube", ""])])
        let inventory = SourceInventory(name: "Lagerliste", tables: [first])
        _ = try XCTUnwrap(shelf.create(from: inventory, table: first, mapping: StashShelf.suggest(first, in: inventory, packs: []),
                                       name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        let file = SourceFile(id: "att9", name: "at_att9_blatt.pdf", remote: try XCTUnwrap(URL(string: "https://example.org/blatt.pdf")),
                              type: "application/pdf")
        let second = sheet(["Name", "Datei"], keys: keys, rows: [("rec1", ["Schraube", ""]), ("rec2", ["Mutter", file.name])])
        var port = FakePort(pull: SourcePull(table: second, files: [file.name: file], complete: true))
        let quick = port
        shelf.sourcePorts = { [quick] }
        await shelf.pull(dataset.id)
        XCTAssertTrue(shelf.apply(dataset.id))
        let context = try shelf.host(for: dataset.id).context
        let paper = shelf.folders(for: dataset).attachments.appendingPathComponent(file.name)
        XCTAssertTrue(FileManager.default.fileExists(atPath: paper.path))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 1)
        XCTAssertTrue(shelf.undo(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: paper.path))
        await shelf.pull(dataset.id)
        XCTAssertTrue(shelf.apply(dataset.id))
        port.pause = .seconds(30)
        let slow = port
        shelf.sourcePorts = { [slow] }
        let running = Task { await shelf.pull(dataset.id) }
        while shelf.status[dataset.id]?.isPulling != true { await Task.yield() }
        XCTAssertFalse(shelf.undo(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: paper.path))
        running.cancel()
        await running.value
        XCTAssertTrue(shelf.undo(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 1)
    }

    @MainActor
    func testADatasheetFromAFailedPullStaysFreshSoUndoTakesItBack() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shelf = try StashShelf(space: .area(id: "stash-44556677", title: "Lager", mark: "L", in: folder), defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Datei": "fldB"]
        let first = sheet(["Name", "Datei"], keys: keys, rows: [("rec1", ["Schraube", ""])])
        let inventory = SourceInventory(name: "Lagerliste", tables: [first])
        _ = try XCTUnwrap(shelf.create(from: inventory, table: first, mapping: StashShelf.suggest(first, in: inventory, packs: []),
                                       name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        let papers = try ["x", "y"].map {
            SourceFile(id: "att" + $0, name: "at_att\($0)_blatt.pdf", remote: try XCTUnwrap(URL(string: "https://example.org/\($0).pdf")),
                       type: "application/pdf")
        }
        let second = sheet(["Name", "Datei"], keys: keys, rows: [("rec1", ["Schraube", ""]), ("rec2", ["Mutter", papers.map(\.name).joined(separator: "|")])])
        let pull = SourcePull(table: second, files: Dictionary(uniqueKeysWithValues: papers.map { ($0.name, $0) }), complete: true)
        var failing = FakePort(pull: pull)
        failing.lost = [papers[1].name]
        shelf.sourcePorts = { [failing] }
        await shelf.pull(dataset.id)
        guard case .failed = shelf.status[dataset.id] else { return XCTFail("\(String(describing: shelf.status[dataset.id]))") }
        XCTAssertNil(shelf.plan(of: dataset.id))
        let attachments = shelf.folders(for: dataset).attachments
        let early = attachments.appendingPathComponent(papers[0].name)
        XCTAssertTrue(FileManager.default.fileExists(atPath: early.path))
        shelf.sourcePorts = { [FakePort(pull: pull)] }
        await shelf.pull(dataset.id)
        XCTAssertEqual(shelf.prepared[dataset.id]?.fresh, Set(papers.map(\.name)))
        XCTAssertTrue(shelf.apply(dataset.id))
        let context = try shelf.host(for: dataset.id).context
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 2)
        XCTAssertTrue(shelf.undo(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Attachment>()), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: early.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: attachments.appendingPathComponent(papers[1].name).path))
    }

    @MainActor
    func testAnAttachmentTheSourceRefusesIsNamedInPlanAndReceiptAndNeverBecomesAConflict() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shelf = try StashShelf(space: .area(id: "stash-33445566", title: "Lager", mark: "L", in: folder), defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Bild": "fldB"]
        let photos = try ["a", "b"].map {
            SourceFile(id: "att" + $0, name: "at_att\($0)_foto.jpg", remote: try XCTUnwrap(URL(string: "https://example.org/\($0).jpg")),
                       type: "image/jpeg")
        }
        let files = Dictionary(uniqueKeysWithValues: photos.map { ($0.name, $0) })
        let first = sheet(["Name", "Bild"], keys: keys, rows: [("rec1", ["Schraube", photos[0].name])], hints: ["Bild": .image])
        var refusing = FakePort(pull: SourcePull(table: first, files: files, complete: true))
        refusing.refused = [photos[1].name]
        let loaded = try await StashShelf.load(refusing, link: link, scratch: folder.appendingPathComponent("Einlesen"))
        XCTAssertTrue(loaded.unloaded.isEmpty)
        XCTAssertEqual(loaded.images.map(\.lastPathComponent), [photos[0].name])
        _ = try XCTUnwrap(shelf.create(from: loaded, table: first, mapping: StashShelf.suggest(first, in: loaded, packs: []),
                                       name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        let second = sheet(["Name", "Bild"], keys: keys, rows: [("rec1", ["Schraube", photos[0].name]), ("rec2", ["Mutter", photos[1].name])],
                           hints: ["Bild": .image])
        refusing.pull = SourcePull(table: second, files: files, complete: true)
        let setup = try await StashShelf.load(refusing, link: link, scratch: folder.appendingPathComponent("Nochmal"))
        XCTAssertEqual(setup.unloaded, [photos[1].name])
        let port = refusing
        shelf.sourcePorts = { [port] }
        await shelf.pull(dataset.id)
        let plan = try XCTUnwrap(shelf.plan(of: dataset.id))
        XCTAssertEqual(plan.unloaded, [photos[1].name])
        XCTAssertTrue(plan.conflicts.isEmpty)
        XCTAssertEqual(plan.summary, SyncSummary(added: 1, unloaded: [photos[1].name]))
        XCTAssertEqual(plan.summary.text, "1 neu, 1 Anhang nicht geladen: " + photos[1].name)
        XCTAssertTrue(shelf.apply(dataset.id))
        let receipt = try XCTUnwrap(SourceSyncStore.snapshots(in: SourceSyncStore.folder(for: dataset, in: shelf.space.root)).last)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try decoder.decode(SyncSnapshot.self, from: Data(contentsOf: receipt)).summary.unloaded, [photos[1].name])
        let legacy = try decoder.decode(SyncSummary.self, from: Data(#"{"added":1}"#.utf8))
        XCTAssertEqual(legacy, SyncSummary(added: 1))
        await shelf.pull(dataset.id)
        XCTAssertNil(shelf.plan(of: dataset.id))
        guard case .idle = shelf.status[dataset.id] else { return XCTFail("\(String(describing: shelf.status[dataset.id]))") }
    }

    @MainActor
    func testARenameMovesEveryOriginTheReceiptCountsWhatHappenedAndAReturningRowLeavesTheArchive() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let link = DatasetLink(kind: "airtable", inlet: "i", space: "appX", spaceName: "Artikel", table: "tblY", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Bestand": "fldB"]
        let first = sheet(["Name", "Menge"], keys: ["Name": "fldA", "Menge": "fldB"], rows: [("rec1", ["Schraube", "10"]), ("rec2", ["Mutter", "5"]), ("rec3", ["Scheibe", "7"])])
        let mapping = StashShelf.suggest(first, in: SourceInventory(name: "Lagerliste", tables: [first]), packs: [])
        _ = try XCTUnwrap(SourceImportStore.write(SourceInventory(name: "Lagerliste", tables: [first]), table: first, mapping: mapping,
                                                  into: context, origin: OriginStamp(src: link.source, at: Date())))
        func apply(_ plan: SyncPlan, _ choices: SyncChoices) throws -> SyncReceipt {
            try XCTUnwrap(SourceSyncStore.apply(plan, choices: choices, link: link, images: folder.appendingPathComponent("Images"),
                                                attachments: folder.appendingPathComponent("Attachments"),
                                                folder: folder.appendingPathComponent("Abgleich"), files: [:], context: context))
        }
        let renamed = sheet(["Name", "Bestand"], keys: keys, rows: [("rec1", ["Schraube M3", "10"]), ("rec2", ["Mutter", "5"])])
        let second = await SyncPlanEngine.plan(SourcePull(table: renamed, complete: true), mapping: mapping, items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertEqual(second.renamed, [SyncPlan.ColumnRename(from: "Menge", to: "Bestand")])
        XCTAssertEqual(second.gone.map(\.key), ["rec3"])
        XCTAssertEqual(try apply(second, SyncChoices()).summary, SyncSummary(changed: 1, columns: 1))
        XCTAssertEqual(try item("rec3", in: context).status, .active)
        XCTAssertEqual(OriginEngine.decode(try item("rec2", in: context).originJSON)?.values, ["Name": "Mutter", "Bestand": "5"])
        let upstream = sheet(["Name", "Bestand"], keys: keys, rows: [("rec1", ["Schraube M3", "10"]), ("rec2", ["Mutter", "6"])])
        let third = await SyncPlanEngine.plan(SourcePull(table: upstream, complete: true), mapping: second.mapping,
                                              items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertEqual(third.changes.map(\.conflict), [false])
        XCTAssertEqual(try apply(third, SyncChoices(archiveGone: true)).summary, SyncSummary(changed: 1, gone: 1))
        XCTAssertEqual(try item("rec3", in: context).status, .archived)
        let returned = sheet(["Name", "Bestand"], keys: keys, rows: [("rec1", ["Schraube M3", "10"]), ("rec2", ["Mutter", "6"]), ("rec3", ["Scheibe", "7"])])
        let fourth = await SyncPlanEngine.plan(SourcePull(table: returned, complete: true), mapping: third.mapping,
                                               items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertEqual(fourth.back.map(\.key), ["rec3"])
        XCTAssertTrue(fourth.added.isEmpty)
        XCTAssertFalse(fourth.isSafe)
        XCTAssertEqual(try apply(fourth, SyncChoices()).summary, SyncSummary(back: 1))
        XCTAssertEqual(try item("rec3", in: context).status, .active)
        let fifth = await SyncPlanEngine.plan(SourcePull(table: returned, complete: true), mapping: fourth.mapping,
                                              items: try context.fetch(FetchDescriptor<Item>()))
        XCTAssertTrue(fifth.isEmpty, "\(fifth.summary)")
    }

    @MainActor
    func testAnImageColumnWithAFileThatDidNotArriveIsNoConflict() async throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let folder = try scratchFolder()
        let download = folder.appendingPathComponent("Download")
        try FileManager.default.createDirectory(at: download, withIntermediateDirectories: true)
        let photo = download.appendingPathComponent("at_1_a.jpg")
        try Data([1, 2, 3]).write(to: photo)
        let table = sheet(["Name", "Bild"], keys: ["Name": "fldA", "Bild": "fldB"], rows: [("rec1", ["Schraube", "at_1_a.jpg|at_2_b.pdf"])],
                          hints: ["Bild": .image])
        let inventory = SourceInventory(name: "Lagerliste", tables: [table], images: [photo])
        let mapping = StashShelf.suggest(table, in: inventory, packs: [])
        XCTAssertEqual(mapping.column(for: .image), "Bild")
        _ = try XCTUnwrap(SourceImportStore.write(inventory, table: table, mapping: mapping, into: context, images: folder.appendingPathComponent("Images"),
                                                  origin: OriginStamp(src: "airtable/appX/tblY", at: Date())))
        let screw = try item("rec1", in: context)
        XCTAssertEqual(screw.imageFile, "at_1_a.jpg")
        let plan = await SyncPlanEngine.plan(SourcePull(table: table, complete: true), mapping: mapping, items: [screw])
        XCTAssertTrue(plan.isEmpty, "\(plan.changes)")
        XCTAssertTrue(OriginEngine.changedLocally(screw, mapping: mapping).isEmpty)
    }

    @MainActor
    func testAPreparedPlanIsCheckedAgainstLaterEditsAndNeverAddsARowTwice() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shelf = try StashShelf(space: .area(id: "stash-99887766", title: "Lager", mark: "L", in: folder), defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Menge": "fldB"]
        let first = sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "5"])])
        let inventory = SourceInventory(name: "Lagerliste", tables: [first])
        _ = try XCTUnwrap(shelf.create(from: inventory, table: first, mapping: StashShelf.suggest(first, in: inventory, packs: []), name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        let second = sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "8"]), ("rec2", ["Mutter", "3"])])
        shelf.sourcePorts = { [FakePort(pull: SourcePull(table: second, complete: true))] }
        await shelf.pull(dataset.id)
        let prepared = try XCTUnwrap(shelf.prepared[dataset.id])
        XCTAssertTrue(prepared.plan.conflicts.isEmpty)
        let context = try shelf.host(for: dataset.id).context
        try item("rec1", in: context).quantity = 2
        try context.save()
        XCTAssertFalse(shelf.apply(dataset.id))
        let conflict = try XCTUnwrap(shelf.plan(of: dataset.id)?.conflicts.first)
        XCTAssertEqual(conflict.local, "2")
        XCTAssertEqual(try item("rec1", in: context).quantity, 2)
        XCTAssertTrue(shelf.apply(dataset.id, choices: SyncChoices(keepLocal: [conflict.id])))
        XCTAssertEqual(try item("rec1", in: context).quantity, 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 2)
        shelf.prepared[dataset.id] = prepared
        XCTAssertFalse(shelf.apply(dataset.id))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Item>()), 2)
        XCTAssertEqual(try item("rec1", in: context).quantity, 2)
    }

    @MainActor
    func testAClockPullKeepsAPendingPlanAndACancelledPullIsNoFailure() async throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shelf = try StashShelf(space: .area(id: "stash-44332211", title: "Lager", mark: "L", in: folder), defaults: defaults)
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        let keys = ["Name": "fldA", "Menge": "fldB"]
        let first = sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "5"])])
        let inventory = SourceInventory(name: "Lagerliste", tables: [first])
        _ = try XCTUnwrap(shelf.create(from: inventory, table: first, mapping: StashShelf.suggest(first, in: inventory, packs: []), name: "Lagerliste", link: link))
        let dataset = try XCTUnwrap(shelf.datasets.last)
        var port = FakePort(pull: SourcePull(table: sheet(["Name", "Menge"], keys: keys, rows: [("rec1", ["Schraube", "8"])]), complete: true))
        port.incremental = SourcePull(table: sheet(["Name", "Menge"], keys: keys, rows: []), complete: false)
        let steady = port
        shelf.sourcePorts = { [steady] }
        await shelf.pull(dataset.id, manual: false)
        XCTAssertEqual(shelf.status[dataset.id], .ready(SyncSummary(changed: 1)))
        await shelf.pull(dataset.id, manual: false)
        XCTAssertEqual(shelf.status[dataset.id], .ready(SyncSummary(changed: 1)))
        XCTAssertEqual(shelf.plan(of: dataset.id)?.changes.map(\.incoming), ["8"])
        port.pause = .seconds(30)
        let slow = port
        shelf.sourcePorts = { [slow] }
        let running = Task { await shelf.pull(dataset.id) }
        running.cancel()
        await running.value
        XCTAssertEqual(shelf.status[dataset.id], .ready(SyncSummary(changed: 1)))
        XCTAssertNotNil(shelf.plan(of: dataset.id))
    }

    @MainActor
    func testClocksRunOnlyWithPortsAndStopOnRequestAndOnRemove() throws {
        let folder = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shelf = try StashShelf(space: .area(id: "stash-55667788", title: "Lager", mark: "L", in: folder), defaults: defaults)
        let made = try XCTUnwrap(shelf.create(name: "Lagerliste"))
        shelf.setLink(made.id, DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste",
                                           cadence: 900))
        XCTAssertEqual(shelf.ticking, [])
        shelf.sourcePorts = { [] }
        XCTAssertEqual(shelf.ticking, [made.id])
        shelf.stopClocks()
        XCTAssertEqual(shelf.ticking, [])
        shelf.setCadence(made.id, seconds: 3600)
        XCTAssertEqual(shelf.ticking, [made.id])
        shelf.setCadence(made.id, seconds: 0)
        XCTAssertEqual(shelf.ticking, [])
        shelf.setCadence(made.id, seconds: 900)
        shelf.remove(made.id)
        XCTAssertEqual(shelf.ticking, [])
    }

    @MainActor
    func testAStoreIsCopiedOnceBeforeItFirstOpensWithTheSourceAttributes() throws {
        let root = try scratchFolder()
        let dataset = StashDataset(id: "a1", name: "Alt", mark: "A", store: "Datensatz-a1.store")
        let url = root.appendingPathComponent(dataset.store)
        do {
            let schema = Schema([EarlierShape.Item.self])
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let item = EarlierShape.Item(position: 7)
            item.name = "Alt 7"
            container.mainContext.insert(item)
            try container.mainContext.save()
        }
        XCTAssertFalse(try columns(of: url).contains("ZSOURCEKEY"))
        let host = try StashHost(dataset: dataset, root: root)
        let items = try host.context.fetch(FetchDescriptor<Item>())
        XCTAssertEqual(items.map(\.name), ["Alt 7"])
        XCTAssertEqual(items.map(\.sourceKey), [""])
        XCTAssertTrue(try columns(of: url).contains("ZSOURCEKEY"))
        let safe = BackupStore.folder(in: root)
        let copies = try FileManager.default.contentsOfDirectory(atPath: safe.path).filter { $0.hasPrefix(dataset.store + "-") }
        XCTAssertEqual(copies.count, 1)
        let copy = safe.appendingPathComponent(copies[0]).appendingPathComponent(dataset.store)
        XCTAssertFalse(try columns(of: copy).contains("ZSOURCEKEY"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: BackupStore.marker(for: url, in: root).path))
        try BackupStore.secure(store: url, in: root, at: Date().addingTimeInterval(60))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: safe.path).filter { $0.hasPrefix(dataset.store + "-") }.count, 1)
    }

    private func columns(of store: URL) throws -> [String] {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(store.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = handle else {
            sqlite3_close(handle)
            throw CocoaError(.fileReadCorruptFile)
        }
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(ZITEM)", -1, &statement, nil) == SQLITE_OK, let statement else { return [] }
        defer { sqlite3_finalize(statement) }
        var names: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let text = sqlite3_column_text(statement, 1) { names.append(String(cString: text)) }
        }
        return names
    }

    @MainActor
    func testReviewCountInTheStoreMatchesTheItemCount() throws {
        let container = try memoryContainer()
        let context = container.mainContext
        let marks: [(String, String)] = [("Ja", "hoch"), ("Nein (ca. 4)", "hoch"), ("Ja", "niedrig"), ("Nein", "niedrig"), ("", "")]
        for (index, mark) in marks.enumerated() {
            let item = Item(position: index + 1)
            item.quantityConfirmed = mark.0
            item.confidence = mark.1
            context.insert(item)
        }
        try context.save()
        XCTAssertEqual(SignalEngine.review(in: context), SignalEngine.review(try context.fetch(FetchDescriptor<Item>())))
        XCTAssertEqual(SignalEngine.review(in: context), 3)
    }
}

private struct FakePort: DatasetSourcePort {
    var pull: SourcePull?
    var incremental: SourcePull?
    var pause: Duration?
    var failure: SourceFailure?
    var lost: Set<String> = []
    var refused: Set<String> = []

    init(pull: SourcePull) {
        self.pull = pull
    }

    init(failure: SourceFailure) {
        self.failure = failure
    }

    var kind: String { "fake" }
    var inlet: String { "i1" }
    var title: String { "Fake" }

    func spaces() async throws -> [SourceChoice] { [] }

    func sheets(in space: String) async throws -> [SourceSheet] { [] }

    func pull(_ link: DatasetLink, since: Date?, progress: @escaping @Sendable (Int) -> Void) async throws -> SourcePull {
        if let pause { try await Task.sleep(for: pause) }
        if let failure { throw failure }
        guard let pull = since == nil ? pull : incremental ?? pull else { throw SourceFailure.notFound }
        progress(pull.table.rows.count)
        return pull
    }

    func fetch(_ files: [SourceFile], into folder: URL) async throws -> SourceFetch {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var found: [String: URL] = [:]
        for file in files where !lost.contains(file.name) && !refused.contains(file.name) {
            let target = folder.appendingPathComponent(file.name)
            try Data([1, 2, 3]).write(to: target)
            found[file.name] = target
        }
        let missing = files.filter { lost.contains($0.name) }.count
        if missing > 0 { throw SourceFailure.missingFiles(missing) }
        return SourceFetch(files: found, skipped: files.map(\.name).filter { refused.contains($0) })
    }
}

private enum EarlierShape {
    @Model
    final class Item {
        @Attribute(.unique, originalName: "pos") var position: Int
        var container: String = ""
        @Attribute(originalName: "hauptkategorie") var mainCategory: String = ""
        @Attribute(originalName: "unterkategorie") var subcategory: String = ""
        @Attribute(originalName: "bezeichnung") var name: String = ""
        @Attribute(originalName: "menge") var quantity: Int = 0
        @Attribute(originalName: "mengeGesichert") var quantityConfirmed: String = ""
        @Attribute(originalName: "bauformMasse") var dimensionsNote: String = ""
        @Attribute(originalName: "elektrischeParameter") var electricalParameters: String = ""
        @Attribute(originalName: "hersteller") var manufacturer: String = ""
        @Attribute(originalName: "typModell") var modelType: String = ""
        @Attribute(originalName: "herstellerArtikelnr") var manufacturerNumber: String = ""
        var ean: String = ""
        @Attribute(originalName: "einheit") var unit: String = ""
        @Attribute(originalName: "breiteMM") var widthMM: Double?
        @Attribute(originalName: "hoeheMM") var heightMM: Double?
        @Attribute(originalName: "tiefeMM") var depthMM: Double?
        @Attribute(originalName: "laengeMM") var lengthMM: Double?
        @Attribute(originalName: "spannungV") var voltageV: Double?
        @Attribute(originalName: "stromA") var currentA: Double?
        @Attribute(originalName: "rastermassMM") var pitchMM: Double?
        var tags: String = ""
        @Attribute(originalName: "produktlink") var productLink: String = ""
        @Attribute(originalName: "datenblattLink") var datasheetLink: String = ""
        @Attribute(originalName: "zustand") var condition: String = ""
        @Attribute(originalName: "konfidenz") var confidence: String = ""
        @Attribute(originalName: "quelleFoto") var photoSource: String = ""
        var sfSymbol: String = ""
        @Attribute(originalName: "referenzlink") var referenceLink: String = ""
        @Attribute(originalName: "bilddatei") var imageFile: String = ""
        @Attribute(originalName: "minMenge") var minQuantity: Int = 0
        var statusRaw: String = "aktiv"
        @Attribute(originalName: "weitereBilder") var extraImages: String = ""
        var targetQuantity: Int = 0
        var extraFieldsJSON: String = ""

        init(position: Int) {
            self.position = position
        }
    }
}

final class PackTests: XCTestCase {
    static let shippedRules: [(id: String, wenn: String, text: String)] = [
        ("menge_ungesichert", "beginnt(menge_gesichert, \"Nein\")", "Menge nur geschätzt, bitte zählen oder bestätigen."),
        ("konfidenz_niedrig", "konfidenz == \"niedrig\"", "Erkennung unsicher, bitte ansehen."),
        ("konfidenz_ohne_grund", "konfidenz == \"hoch\" and beginnt(menge_gesichert, \"Nein\")", "Widerspruch: Menge nicht gesichert, aber Konfidenz hoch."),
        ("bild_fehlt", "bild == \"\"", "Kein Zuschnitt, es bleibt das Symbol."),
        ("bild_ohne_datei", "bild != \"\" and bild_vorhanden == \"Nein\"", "Bilddatei genannt, aber nicht in der Kassette."),
        ("spannung_ohne_beleg", "spannung != \"\" and elektrische == \"\"", "Spannung ohne Beleg in den elektrischen Angaben."),
        ("einheit_unbekannt", "einheit nicht_in [\"Stk\",\"Satz\"]", "Einheit nicht vorgesehen."),
        ("kategorie_unbekannt",
         "gruppe nicht_in [\"Elektronik\",\"Elektrotechnik\",\"Lichttechnik\",\"Werkzeug\",\"Befestigung\",\"Verbrauchsmaterial\",\"Aufbewahrung\"]",
         "Neue Hauptkategorie, bitte bestätigen."),
        ("ohne_container", "ort == \"\"", "Kein Container angegeben."),
        ("ohne_titel", "titel == \"\"", "Keine Bezeichnung."),
    ]

    private func scratchFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func installPack(in packs: URL, extraRules: [[String: String]] = []) throws {
        let folder = packs.appendingPathComponent("einlesen-aus-fotos", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("vehikel"), withIntermediateDirectories: true)
        let rules = Self.shippedRules.map { ["id": $0.id, "fuer": "Prüfen", "wenn": $0.wenn, "text": $0.text] } + extraRules
        let object: [String: Any] = [
            "name": "einlesen-aus-fotos", "version": 2, "anzeige": "Einlesen aus Fotos",
            "felder": [["spalte": "Pos", "rolle": "number"], ["spalte": "Bilddatei", "rolle": "image"], ["spalte": "Einheit", "rolle": "unit"]],
            "regeln": rules + [["id": "export", "fuer": "Export", "wenn": "titel == \"\"", "text": "x"]],
            "auftrag": ["felder": ["pack", "version", "beipackzettel_format", "ziel_datensatz"], "beispiel": ["beipackzettel_format": 1]],
            "wissen": "wissen.md", "anleitung": "anleitung.md", "vehikel": ["gemini": "vehikel/gemini.md", "flucht": "../../geheim.md"],
        ]
        try JSONSerialization.data(withJSONObject: object).write(to: folder.appendingPathComponent("pack.json"))
        try Data("# Wissen\nErfinde nichts.".utf8).write(to: folder.appendingPathComponent("wissen.md"))
        let handout = "# Auftrag\n\nKopiere alles ab der nächsten Zeile.\n\n---\n\nZiel: {{ziel_datensatz}}\nWerkzeug: {{werkzeug}}\n\n## Auftragskennung\n\n"
            + "- pack: einlesen-aus-fotos\n- ziel_datensatz: <hier trägt alfa_os den Namen des Datensatzes ein>\n- werkzeug: <Werkzeug>\n"
        try Data(handout.utf8).write(to: folder.appendingPathComponent("anleitung.md"))
        try Data("# Vehikel: Gemini\nZuschnitte sofort sichern.".utf8).write(to: folder.appendingPathComponent("vehikel/gemini.md"))
    }

    private func item(_ change: (Item) -> Void = { _ in }) -> Item {
        let item = Item(position: 1)
        item.name = "Breadboard"
        item.container = "Container 1"
        item.mainCategory = "Elektronik"
        item.unit = "Stk"
        item.quantityConfirmed = "Ja"
        item.confidence = "hoch"
        item.imageFile = "pos_1.png"
        change(item)
        return item
    }

    private func fired(_ item: Item) throws -> [String] {
        try Self.shippedRules.compactMap { rule in
            let parsed = try XCTUnwrap(PackRuleParser.parse(rule.wenn), rule.id)
            return PackRuleEngine.holds(parsed, for: item, image: "Bilddatei") ? rule.id : nil
        }
    }

    func testDatasetsWithoutPacksStillLoadAndPacksSurviveOnTheAnchor() throws {
        let folder = try scratchFolder()
        let url = folder.appendingPathComponent("datasets.json")
        let old = #"[{"id":"main","mark":"DS","name":"DIY Stash","store":"DIYStash.store"},{"id":"ab12cd34","mark":"M","name":"Muster","store":"Datensatz-ab12cd34.store"}]"#
        try Data(old.utf8).write(to: url)
        let store = DatasetStore(url: url)
        var loaded = store.load()
        XCTAssertEqual(loaded.map(\.packs), [[], []])
        store.save(loaded)
        XCTAssertFalse(try String(contentsOf: url, encoding: .utf8).contains("packs"))
        loaded[0].packs = ["einlesen-aus-fotos"]
        loaded[1].packs = ["elektrik", "einlesen-aus-fotos"]
        store.save(loaded)
        let again = store.load()
        XCTAssertEqual(again.map(\.packs), [["einlesen-aus-fotos"], ["elektrik", "einlesen-aus-fotos"]])
        XCTAssertEqual(again.first?.store, StashDataset.first.store)
    }

    @MainActor
    func testEveryShippedRuleParsesAndJudgesFixtureItems() throws {
        XCTAssertEqual(try fired(item()), [])
        XCTAssertEqual(try fired(item { $0.quantityConfirmed = "Nein (ca. 20)" }), ["menge_ungesichert", "konfidenz_ohne_grund"])
        XCTAssertEqual(try fired(item {
            $0.quantityConfirmed = "Nein"
            $0.confidence = "niedrig"
        }), ["menge_ungesichert", "konfidenz_niedrig"])
        XCTAssertEqual(try fired(item { $0.imageFile = "" }), ["bild_fehlt"])
        XCTAssertEqual(try fired(item {
            $0.imageFile = ""
            $0.extraFields = ["Bilddatei": "pos_1.png"]
        }), ["bild_ohne_datei"])
        XCTAssertEqual(try fired(item { $0.voltageV = 5 }), ["spannung_ohne_beleg"])
        XCTAssertEqual(try fired(item {
            $0.voltageV = 5
            $0.electricalParameters = "5 V laut Etikett"
        }), [])
        XCTAssertEqual(try fired(item { $0.unit = "Meter" }), ["einheit_unbekannt"])
        XCTAssertEqual(try fired(item { $0.unit = "Satz" }), [])
        XCTAssertEqual(try fired(item { $0.mainCategory = "Seifen" }), ["kategorie_unbekannt"])
        XCTAssertEqual(try fired(item { $0.container = "" }), ["ohne_container"])
        XCTAssertEqual(try fired(item { $0.name = "" }), ["ohne_titel"])
    }

    func testUnknownTokensLeaveARuleUnreadAndUnjudged() throws {
        for broken in ["konfidenz ~= \"x\"", "endet(titel, \"x\")", "titel == ", "einheit nicht_in [\"Stk\"", "titel == \"offen",
                       "(konfidenz == \"hoch\"", "konfidenz == \"hoch\" und titel == \"\"", "titel == \"\" or", "rm(titel)"] {
            XCTAssertNil(PackRuleParser.parse(broken), broken)
        }
        XCTAssertNotNil(PackRuleParser.parse("(konfidenz == \"hoch\" or konfidenz == \"mittel\") and menge >= 2"))
        let packs = try scratchFolder()
        try installPack(in: packs, extraRules: [["id": "kaputt", "fuer": "Prüfen", "wenn": "titel ~ \"x\"", "text": "Nie"]])
        let pack = try XCTUnwrap(PackStore.packs(root: packs).first)
        XCTAssertEqual(pack.unreadable, ["kaputt"])
        XCTAssertEqual(pack.checks.map(\.rule), Self.shippedRules.map(\.id))
        XCTAssertEqual(pack.info.rules, Self.shippedRules.count)
        XCTAssertEqual(pack.info.version, "2")
        XCTAssertEqual(pack.info.vehicles, ["gemini"])
        XCTAssertTrue(pack.info.hasKnowledge)
        XCTAssertNil(pack.text(pack.vehicles["flucht"]))
    }

    @MainActor
    func testPacksPerDatasetEquipChecksAndTheHandoutRecordsOneOrder() throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        try installPack(in: packs)
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-a1b2c3d4", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        XCTAssertEqual(shelf.installedPacks.map(\.id), ["einlesen-aus-fotos"])
        XCTAssertNil(shelf.knowledge())
        let made = try XCTUnwrap(shelf.create(name: "Fotokiste"))
        shelf.setPack("Einlesen aus Fotos", active: true, in: made.id)
        XCTAssertEqual(shelf.packs(of: made.id), ["einlesen-aus-fotos"])
        XCTAssertEqual(shelf.current.app.checks.count, Self.shippedRules.count)
        XCTAssertEqual(shelf.first.app.checks, [])
        XCTAssertEqual(shelf.knowledge()?.dataset, "Fotokiste")
        XCTAssertEqual(shelf.knowledge()?.packs.map(\.text), ["# Wissen\nErfinde nichts."])

        guard case .ready(let plain) = shelf.handout(pack: nil, vehicle: nil) else { return XCTFail("kein Text") }
        XCTAssertEqual(plain.target, "Fotokiste")
        XCTAssertTrue(plain.order.hasPrefix("A-"))
        XCTAssertEqual(plain.vehicles, ["gemini"])
        XCTAssertTrue(plain.text.contains("## Auftragskennung (von alfa_os)\n\n- auftrag: " + plain.order))
        XCTAssertTrue(plain.text.contains("Ziel: Fotokiste"))
        XCTAssertTrue(plain.text.contains("- ziel_datensatz: Fotokiste\n- werkzeug: <Werkzeug>"))
        XCTAssertFalse(plain.text.contains("{{ziel_datensatz}}"))
        XCTAssertTrue(plain.text.contains("Werkzeug: {{werkzeug}}"))
        XCTAssertFalse(plain.text.contains("## Werkzeug"))
        let rule = try XCTUnwrap(plain.text.range(of: "---"))
        let block = try XCTUnwrap(plain.text.range(of: "## Auftragskennung (von"))
        XCTAssertLessThan(rule.lowerBound, block.lowerBound)
        let orders = PackOrderStore.folder(in: space.root)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: orders.path), [plain.order + ".json"])
        let stored = try XCTUnwrap(PackOrderStore.load(plain.order, in: space.root))
        XCTAssertEqual(stored.target, "Fotokiste")
        XCTAssertEqual(stored.dataset, made.id)
        XCTAssertEqual(stored.format, "1")
        XCTAssertNil(stored.vehicle)

        guard case .ready(let tooled) = shelf.handout(pack: "einlesen-aus-fotos", vehicle: "Gemini") else { return XCTFail("kein Text") }
        XCTAssertTrue(tooled.text.contains("- werkzeug: gemini"))
        XCTAssertTrue(tooled.text.contains("Werkzeug: gemini\n"))
        XCTAssertTrue(tooled.text.hasSuffix("## Werkzeug: gemini\n\n# Vehikel: Gemini\nZuschnitte sofort sichern.\n"))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: orders.path).count, 2)
        XCTAssertEqual(shelf.handout(pack: nil, vehicle: "chatgpt"), .unknownVehicle("chatgpt", vehicles: ["gemini"]))
        XCTAssertEqual(shelf.handout(pack: nil, vehicle: "flucht"), .unknownVehicle("flucht", vehicles: ["gemini"]))
        XCTAssertEqual(shelf.handout(pack: "elektrik", vehicle: nil), .unknownPack("elektrik", installed: ["einlesen-aus-fotos"]))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: orders.path).count, 2)

        let again = try StashShelf(space: space, defaults: defaults, packs: packs)
        XCTAssertEqual(again.dataset.id, made.id)
        XCTAssertEqual(again.current.app.checks.count, Self.shippedRules.count)
        again.setPack("einlesen-aus-fotos", active: false, in: made.id)
        XCTAssertEqual(again.current.app.checks, [])
        XCTAssertEqual(DatasetStore.live(space).load().map(\.packs), [[], []])
    }

    @MainActor
    func testAnImportNamingAnInstalledPackSwitchesItOnAndGaitReachesEveryHost() throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        try installPack(in: packs)
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-e5f6a7b8", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        shelf.use(gait: .sober)
        XCTAssertEqual(shelf.current.app.gait, .sober)
        XCTAssertEqual(shelf.current.app.stage.tempo, .brisk)
        let file = folder.appendingPathComponent("quelle.csv")
        try Data("Pos;Artikelbezeichnung;Einheit\n1;Breadboard;Stk\n2;Litze;Meter\n".utf8).write(to: file)
        let table = try XCTUnwrap(SourceEngine.table(file))
        let inventory = SourceInventory(name: "Fotokiste", tables: [table])
        var mapping = StashShelf.suggest(table, in: inventory, packs: [])
        mapping.pack = "einlesen-aus-fotos"
        _ = try XCTUnwrap(shelf.create(from: inventory, table: table, mapping: mapping, name: "Fotokiste"))
        let made = try XCTUnwrap(shelf.datasets.last)
        XCTAssertEqual(shelf.packs(of: made.id), ["einlesen-aus-fotos"])
        XCTAssertEqual(shelf.current.app.checks.count, Self.shippedRules.count)
        XCTAssertEqual(shelf.current.app.gait, .sober)
        XCTAssertTrue(shelf.current.app.toast?.contains("Einlesen aus Fotos") ?? false)
        XCTAssertEqual(shelf.source(of: made.id)?.pack, "einlesen-aus-fotos")
        XCTAssertEqual(shelf.source(of: made.id)?.name, "Fotokiste")
        XCTAssertNotNil(shelf.source(of: made.id)?.read)
        XCTAssertNil(shelf.source(of: space.first.id))
        XCTAssertEqual(shelf.imagesFolder(of: made.id), shelf.folders(for: made).images)
        mapping.pack = "Beipackzettel"
        _ = try XCTUnwrap(shelf.create(from: inventory, table: table, mapping: mapping, name: "Kassette"))
        XCTAssertEqual(shelf.packs(of: try XCTUnwrap(shelf.datasets.last).id), [])
    }

    @MainActor
    func testNichtInComparesNumbersTheWayEqualsDoes() throws {
        let outside = try XCTUnwrap(PackRuleParser.parse("pins nicht_in [2, 5]"))
        let same = try XCTUnwrap(PackRuleParser.parse("pins == 2"))
        for (value, expected) in [("2,0", false), ("5 V", false), ("2", false), ("3", true), ("", true)] {
            let entry = item { $0.extraFields = ["Pins": value] }
            XCTAssertEqual(PackRuleEngine.holds(outside, for: entry), expected, value)
        }
        XCTAssertTrue(PackRuleEngine.holds(same, for: item { $0.extraFields = ["pins": "2,0"] }))
        XCTAssertFalse(PackRuleEngine.holds(try XCTUnwrap(PackRuleParser.parse("einheit nicht_in [\"Stk\"]")), for: item()))
    }

    func testPackFilesNeverLeaveTheFolderThroughALink() throws {
        let packs = try scratchFolder()
        try installPack(in: packs)
        let folder = packs.appendingPathComponent("einlesen-aus-fotos", isDirectory: true)
        try Data("geheim".utf8).write(to: packs.appendingPathComponent("geheim.md"))
        let manager = FileManager.default
        try manager.createSymbolicLink(atPath: folder.appendingPathComponent("verweis.md").path, withDestinationPath: "../geheim.md")
        try manager.createSymbolicLink(atPath: folder.appendingPathComponent("vehikel/aussen").path, withDestinationPath: "../..")
        try manager.createSymbolicLink(atPath: folder.appendingPathComponent("innen.md").path, withDestinationPath: "wissen.md")
        let pack = try XCTUnwrap(PackStore.packs(root: packs).first)
        XCTAssertNil(pack.text("verweis.md"))
        XCTAssertNil(pack.text("vehikel/aussen/geheim.md"))
        XCTAssertNil(pack.text("../geheim.md"))
        XCTAssertEqual(pack.text("innen.md"), "# Wissen\nErfinde nichts.")
        XCTAssertEqual(pack.text("vehikel/gemini.md"), "# Vehikel: Gemini\nZuschnitte sofort sichern.")
    }

    func testRuleIdsStayDistinctAndProfileNamesMatchThePackId() throws {
        let packs = try scratchFolder()
        let rule = { (id: Any?) -> [String: Any] in
            var entry: [String: Any] = ["fuer": "Prüfen", "wenn": "titel == \"\"", "text": "Keine Bezeichnung."]
            if let id { entry["id"] = id }
            return entry
        }
        let profile: [String: Any] = ["spalten": ["Pos": "number", "Titel": "title", "Menge": "quantity"]]
        let folders: [(String, [String: Any])] = [
            ("fotos-2", ["pack": "fotos", "quellprofil": profile, "regeln": [rule("x"), rule("x"), rule(nil), rule(3), rule("x-2")]]),
            ("leer", ["name": "", "quellprofil": profile]),
        ]
        for (name, object) in folders {
            let folder = packs.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: object).write(to: folder.appendingPathComponent("pack.json"))
        }
        let installed = PackStore.packs(root: packs)
        XCTAssertEqual(installed.map(\.id), ["fotos-2", "leer"])
        XCTAssertEqual(PackStore.load(root: packs).map(\.name), ["fotos-2", "leer"])
        let checks = try XCTUnwrap(installed.first).checks
        XCTAssertEqual(checks.count, 5)
        XCTAssertEqual(Set(checks.map(\.id)).count, 5)
        XCTAssertEqual(checks.first?.rule, "x")
        XCTAssertTrue(checks.contains { $0.rule == "3" })
    }

    @MainActor
    func testBildReadsTheImageColumnOfTheDatasetImport() throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        try installPack(in: packs)
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-c9d0e1f2", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        let file = folder.appendingPathComponent("quelle.csv")
        try Data("Pos;Artikelbezeichnung;Einheit;Foto\n1;Breadboard;Stk;pos_3.png\n".utf8).write(to: file)
        let table = try XCTUnwrap(SourceEngine.table(file))
        let inventory = SourceInventory(name: "Fotokiste", tables: [table])
        var mapping = StashShelf.suggest(table, in: inventory, packs: [])
        mapping.columns = mapping.columns.map { column in
            var next = column
            if column.name == "Foto" { next.role = .image }
            return next
        }
        _ = try XCTUnwrap(shelf.create(from: inventory, table: table, mapping: mapping, name: "Fotokiste"))
        let made = try XCTUnwrap(shelf.datasets.last)
        shelf.setPack("einlesen-aus-fotos", active: true, in: made.id)
        let entry = try XCTUnwrap(shelf.current.context.fetch(FetchDescriptor<Item>()).first)
        XCTAssertEqual(entry.imageFile, "")
        XCTAssertEqual(entry.extraFields["Foto"], "pos_3.png")
        let fired = shelf.current.app.checks.filter { PackRuleEngine.holds($0.condition, for: entry, image: $0.image) }.map(\.rule)
        XCTAssertTrue(fired.contains("bild_ohne_datei"))
        XCTAssertFalse(fired.contains("bild_fehlt"))
    }

    @MainActor
    func testBildFollowsTheImageColumnWhenTheFirstDatasetIsFilledWithItsPackAlreadyOn() throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        try installPack(in: packs)
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-d1e2f3a4", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        let first = try XCTUnwrap(shelf.datasets.first)
        shelf.setPack("einlesen-aus-fotos", active: true, in: first.id)
        XCTAssertEqual(shelf.current.app.checks.first?.image, "Bilddatei")
        let file = folder.appendingPathComponent("quelle.csv")
        try Data("Pos;Artikelbezeichnung;Einheit;Foto\n1;Breadboard;Stk;pos_3.png\n".utf8).write(to: file)
        let table = try XCTUnwrap(SourceEngine.table(file))
        let inventory = SourceInventory(name: "Fotokiste", tables: [table])
        var mapping = StashShelf.suggest(table, in: inventory, packs: [])
        mapping.pack = nil
        mapping.columns = mapping.columns.map { column in
            var next = column
            if column.name == "Foto" { next.role = .image }
            return next
        }
        _ = try XCTUnwrap(shelf.fill(from: inventory, table: table, mapping: mapping))
        XCTAssertEqual(shelf.datasets.count, 1)
        let entry = try XCTUnwrap(shelf.current.context.fetch(FetchDescriptor<Item>()).first)
        XCTAssertEqual(entry.extraFields["Foto"], "pos_3.png")
        let fired = shelf.current.app.checks.filter { PackRuleEngine.holds($0.condition, for: entry, image: $0.image) }.map(\.rule)
        XCTAssertTrue(fired.contains("bild_ohne_datei"))
        XCTAssertFalse(fired.contains("bild_fehlt"))
    }

    @MainActor
    func testBildFollowsTheImageColumnASyncBrings() async throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        try installPack(in: packs)
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-b5c6d7e8", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        let made = try XCTUnwrap(shelf.create(name: "Lagerliste"))
        shelf.setPack("einlesen-aus-fotos", active: true, in: made.id)
        let host = try shelf.host(for: made.id)
        XCTAssertEqual(host.app.checks.first?.image, "Bilddatei")
        let link = DatasetLink(kind: "fake", inlet: "i1", space: "app1", spaceName: "Basis", table: "tbl1", tableName: "Lagerliste")
        shelf.setLink(made.id, link)
        let columns = ["Name", "Foto"]
        let table = SourceTable(name: "Lagerliste", columns: columns, rows: [["Name": "Breadboard", "Foto": "pos_3.png"]], keys: ["rec1"],
                                columnKeys: ["Name": "fldA", "Foto": "fldB"], hints: ["Foto": .image])
        shelf.sourcePorts = { [FakePort(pull: SourcePull(table: table, files: [:], complete: true))] }
        await shelf.pull(made.id)
        XCTAssertTrue(shelf.apply(made.id))
        XCTAssertEqual(host.app.profile?.column(for: .image), "Foto")
        XCTAssertFalse(host.app.checks.isEmpty)
        XCTAssertTrue(host.app.checks.allSatisfy { $0.image == "Foto" })
    }

    @MainActor
    func testAPackInstalledWhileRunningIsAdoptedAndAnUnrecordedOrderIssuesNothing() throws {
        let folder = try scratchFolder()
        let packs = try scratchFolder()
        let suite = "alfa.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let space = StashSpace.area(id: "stash-a3b4c5d6", title: "Lager", mark: "L", in: folder)
        let shelf = try StashShelf(space: space, defaults: defaults, packs: packs)
        XCTAssertEqual(shelf.installedPacks, [])
        try installPack(in: packs)
        let file = folder.appendingPathComponent("quelle.csv")
        try Data("Pos;Artikelbezeichnung;Einheit\n1;Breadboard;Stk\n".utf8).write(to: file)
        let table = try XCTUnwrap(SourceEngine.table(file))
        let inventory = SourceInventory(name: "Fotokiste", tables: [table])
        var mapping = StashShelf.suggest(table, in: inventory, packs: [])
        mapping.pack = "Einlesen-aus-Fotos"
        _ = try XCTUnwrap(shelf.create(from: inventory, table: table, mapping: mapping, name: "Fotokiste"))
        let made = try XCTUnwrap(shelf.datasets.last)
        XCTAssertEqual(shelf.packs(of: made.id), ["einlesen-aus-fotos"])
        XCTAssertEqual(shelf.current.app.checks.count, Self.shippedRules.count)
        XCTAssertTrue(shelf.current.app.toast?.contains("Einlesen aus Fotos") ?? false)

        let orders = PackOrderStore.folder(in: space.root)
        try Data().write(to: orders)
        XCTAssertEqual(shelf.handout(pack: nil, vehicle: "gemini"), .unrecorded("Einlesen aus Fotos"))
        try FileManager.default.removeItem(at: orders)
        guard case .ready(let issued) = shelf.handout(pack: nil, vehicle: nil) else { return XCTFail("kein Text") }
        XCTAssertNotNil(PackOrderStore.load(issued.order, in: space.root))
    }
}
