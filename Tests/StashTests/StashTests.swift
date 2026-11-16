@testable import Stash
import CoreGraphics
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
