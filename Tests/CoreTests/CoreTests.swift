import Foundation
import XCTest
@testable import Core

final class CoreTests: XCTestCase {
    func testInitialsFollowNameRules() {
        let cases = [("Anna Berg", "AB"), ("Anna", "A"), ("Anna von Berg", "AB"), ("An Ida Cruz", "IC"), ("  ", ""), ("élodie de la Cruz Jr.", "ÉC"), ("(Anna) Berg", "AB"), ("Anna Berg 42", "AB")]
        for (name, expected) in cases {
            XCTAssertEqual(Initials.from(name), expected)
        }
        XCTAssertEqual([Initials.avatar(code: "xy", name: "Anna Berg"), Initials.avatar(code: " ", name: "Anna Berg")], ["xy", "AB"])
    }

    func testCSVTableParsesQuotesBomAndTrimming() throws {
        let table = try CSVTable(data: "\u{FEFF}name, note\r\n a ,\"x, \"\"y\"\"\"\n\nb,c\n")
        XCTAssertEqual(table.headers, ["name", "note"])
        XCTAssertEqual(table.rows, [["name": "a", "note": "x, \"y\""], ["name": "b", "note": "c"]])
    }

    func testCSVTableRejectsBadShapes() {
        XCTAssertThrowsError(try CSVTable(data: "")) { XCTAssertEqual($0 as? CSVFailure, .empty) }
        XCTAssertThrowsError(try CSVTable(data: "a,b\n1,2\n3")) { XCTAssertEqual($0 as? CSVFailure, .inconsistentColumns(line: 3)) }
        XCTAssertThrowsError(try CSVTable(data: "a,a\n1,2")) { XCTAssertEqual($0 as? CSVFailure, .duplicateHeader("a")) }
    }

    func testCSVTableLenientPadsAndTruncates() throws {
        let table = try CSVTable(data: "a,b\n1\n1,2,3", lenient: true)
        XCTAssertEqual(table.rows, [["a": "1", "b": ""], ["a": "1", "b": "2"]])
    }

    func testRowAccessors() {
        let row = ["a": " 7 ", "b": "3.9", "c": "x"]
        XCTAssertEqual(row.string("a"), "7")
        XCTAssertEqual(row.string("missing"), "")
        XCTAssertEqual(row.int("a"), 7)
        XCTAssertEqual(row.int("b"), 3)
        XCTAssertEqual(row.int("c"), 0)
    }

    func testAddressSplit() {
        XCTAssertEqual(AddressSplitParser.parse("Musterstraße 12"), .init(street: "Musterstraße", houseNumber: "12"))
        XCTAssertEqual(AddressSplitParser.parse("12 Main Street"), .init(street: "Main Street", houseNumber: "12"))
        XCTAssertEqual(AddressSplitParser.parse("Hauptstr. 5a"), .init(street: "Hauptstr.", houseNumber: "5a"))
        XCTAssertEqual(AddressSplitParser.parse("Musterweg"), .init(street: "Musterweg", houseNumber: nil))
        XCTAssertEqual(AddressSplitParser.parse("  "), .init(street: "", houseNumber: nil))
        XCTAssertEqual(AddressSplitParser.parse("Hauptstr. 5, 2. Stock"), .init(street: "Hauptstr. 5, 2. Stock", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("Weg 10 - 12"), .init(street: "Weg 10 - 12", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("c/o Müller 5"), .init(street: "c/o Müller 5", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("Hauptstraße 12345"), .init(street: "Hauptstraße 12345", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("Hinterhaus Hauptstr. 5"), .init(street: "Hinterhaus Hauptstr. 5", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("Hof-Weg 3"), .init(street: "Hof-Weg", houseNumber: "3"))
        XCTAssertEqual(AddressSplitParser.parse("Weg – 12"), .init(street: "Weg – 12", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("Weg - 12"), .init(street: "Weg - 12", houseNumber: nil, unclear: true))
        XCTAssertEqual(AddressSplitParser.parse("/ 5"), .init(street: "/ 5", houseNumber: nil, unclear: true))
        XCTAssertTrue(AddressSplitParser.hasExtra("Weg 5 OG"))
        XCTAssertFalse(AddressSplitParser.hasExtra("Weg 5 og2"))
        XCTAssertFalse(AddressSplitParser.hasExtra("Hof-Weg 3"))
    }

    func testHouseNumberRules() {
        XCTAssertTrue(AddressSplitParser.isHouseNumber("12a"))
        XCTAssertTrue(AddressSplitParser.isHouseNumber("3-5"))
        XCTAssertFalse(AddressSplitParser.isHouseNumber("10115"))
        XCTAssertFalse(AddressSplitParser.isHouseNumber("5abcd"))
        XCTAssertFalse(AddressSplitParser.isHouseNumber("a5"))
        XCTAssertFalse(AddressSplitParser.isHouseNumber("5ä"))
    }

    func testNumberAndByteFormats() {
        XCTAssertEqual(Format.number(1_234_567), "1.234.567")
        XCTAssertEqual(Format.bytes(1_000_000), "1 MB")
        XCTAssertEqual(Format.bytes(3_000), "3 KB")
    }

    func testAttachmentSize() {
        XCTAssertEqual(Attachment(filename: "a", mimeType: "text/plain", data: Data(count: 512)).humanSize, "512 B")
        XCTAssertEqual(Attachment(filename: "a", mimeType: "text/plain", data: Data(count: 2048)).humanSize, "2 KB")
        XCTAssertEqual(Attachment(filename: "a", mimeType: "text/plain", data: Data(count: 1_572_864)).humanSize, "1.5 MB")
        XCTAssertEqual(Attachment(filename: "a.pdf", mimeType: "application/pdf", data: Data(count: 3)).id, "a.pdf-3")
    }

    func testAppIdentity() {
        XCTAssertEqual(AppIdentity.keychainPrefix, "com.johannesleoberger.alfaos.")
        XCTAssertEqual(Log.subsystem, AppIdentity.bundleID)
    }

    func testAProbeBuildKeepsItsOwnIdentityAndOthersFallBack() {
        XCTAssertEqual(AppIdentity.identity("com.johannesleoberger.alfaos.probe"), "com.johannesleoberger.alfaos.probe")
        XCTAssertEqual(AppIdentity.identity("com.johannesleoberger.alfaos"), "com.johannesleoberger.alfaos")
        XCTAssertEqual(AppIdentity.identity("com.apple.dt.xctest.tool"), "com.johannesleoberger.alfaos")
        XCTAssertEqual(AppIdentity.identity(nil), "com.johannesleoberger.alfaos")
    }

    func testCompanyValuesDefaultToEmpty() {
        XCTAssertEqual(CompanyValuesStore.valueOrEmpty("test.key.that.is.not.configured"), "")
    }

    func testPlaceholdersAreFilledInOnePassOverTheTemplate() {
        XCTAssertEqual(PlaceholderEngine.fill("{1} / {2}", ["{2}", "b"]), "{2} / b")
        XCTAssertEqual(PlaceholderEngine.fill("{2}{1}{2}", ["a", "{1}"]), "{1}a{1}")
        XCTAssertEqual(PlaceholderEngine.fill("{1}", ["{1}"]), "{1}")
    }

    func testPlaceholdersWithoutValueOrDigitsStayAsWritten() {
        XCTAssertEqual(PlaceholderEngine.fill("{3} {0} {} {x} {+1} { 1} {1", ["a", "b"]), "{3} {0} {} {x} {+1} { 1} {1")
        XCTAssertEqual(PlaceholderEngine.fill("}{1}{", ["a"]), "}a{")
        XCTAssertEqual(PlaceholderEngine.fill("", ["a"]), "")
        XCTAssertEqual(PlaceholderEngine.fill("Ünï {1}ß", ["é"]), "Ünï éß")
    }
}

final class ContainerMoveTests: XCTestCase {
    private func home() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func write(_ text: String, _ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func testTheMoveCopiesTheContainerKeepsItAndOverwritesNothing() throws {
        let home = home()
        let old = home.appendingPathComponent("Library/Containers/x.probe/Data/Library/Application Support")
        let new = home.appendingPathComponent("Library/Application Support")
        try write("bestand", old.appendingPathComponent("DIYStash/DIYStash.store"))
        try write("alt", old.appendingPathComponent("alfa_os/data.sqlite"))
        try write("neu", new.appendingPathComponent("alfa_os/data.sqlite"))
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let report = ContainerMoveStore.run(bundleID: "x.probe", home: home, defaults: defaults)
        XCTAssertEqual(report.copied, ["DIYStash"])
        XCTAssertEqual(report.kept, ["alfa_os/data.sqlite"])
        XCTAssertEqual(try String(contentsOf: new.appendingPathComponent("DIYStash/DIYStash.store"), encoding: .utf8), "bestand")
        XCTAssertEqual(try String(contentsOf: new.appendingPathComponent("alfa_os/data.sqlite"), encoding: .utf8), "neu")
        XCTAssertTrue(FileManager.default.fileExists(atPath: old.appendingPathComponent("DIYStash/DIYStash.store").path))
        XCTAssertFalse(ContainerMoveStore.run(bundleID: "x.probe", home: home, defaults: defaults).ran)
    }

    func testAFreshFileFromAfterTheFirstMoveIsReplacedAndParkedButOlderFilesStay() throws {
        let home = home()
        let old = home.appendingPathComponent("Library/Containers/x.probe/Data/Library/Application Support/alfa_os")
        let own = home.appendingPathComponent("Library/Application Support/alfa_os")
        try write("echt", old.appendingPathComponent("alfa.sqlite"))
        try write("alt-echt", old.appendingPathComponent("Preferences"))
        try write("fremd", own.appendingPathComponent("Preferences"))
        let early = Date(timeIntervalSinceNow: -3600)
        try FileManager.default.setAttributes([.creationDate: early], ofItemAtPath: own.appendingPathComponent("Preferences").path)
        try write("marke", own.appendingPathComponent(".aus-dem-container"))
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: own.appendingPathComponent(".aus-dem-container").path)
        try write("leer", own.appendingPathComponent("alfa.sqlite"))
        try write("leer-wal", own.appendingPathComponent("alfa.sqlite-wal"))
        let report = ContainerMoveStore.run(bundleID: "x.probe", home: home, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        XCTAssertEqual(report.replaced, ["alfa_os/alfa.sqlite", "alfa_os/alfa.sqlite-wal"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: own.appendingPathComponent("alfa.sqlite-wal").path))
        XCTAssertEqual(report.kept, ["alfa_os/Preferences"])
        XCTAssertEqual(try String(contentsOf: own.appendingPathComponent("alfa.sqlite"), encoding: .utf8), "echt")
        XCTAssertEqual(try String(contentsOf: own.appendingPathComponent("Preferences"), encoding: .utf8), "fremd")
        let parked = try FileManager.default.contentsOfDirectory(atPath: own.path).filter { $0.hasPrefix("Entfernt-") }
        XCTAssertEqual(parked.count, 1)
        XCTAssertEqual(try String(contentsOf: own.appendingPathComponent(parked[0]).appendingPathComponent("alfa_os/alfa.sqlite"), encoding: .utf8), "leer")
    }

    func testSettingsFromTheContainerFillOnlyWhatIsMissing() throws {
        let home = home()
        let plist = home.appendingPathComponent("Library/Containers/x.probe/Data/Library/Preferences/x.probe.plist")
        try FileManager.default.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        NSDictionary(dictionary: ["a": "alt", "b": 2]).write(to: plist, atomically: true)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set("neu", forKey: "a")
        let report = ContainerMoveStore.run(bundleID: "x.probe", home: home, defaults: defaults)
        XCTAssertEqual(report.settings, 1)
        XCTAssertEqual(defaults.string(forKey: "a"), "neu")
        XCTAssertEqual(defaults.integer(forKey: "b"), 2)
    }

    func testEarthHasItsRoomsAndCanMove() {
        let home = home()
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let earth = EarthFolderStore.prepare(EarthFolderStore.folder(defaults: defaults, home: home))
        XCTAssertEqual(earth.lastPathComponent, "alfa_earth")
        for room in EarthFolderStore.rooms {
            XCTAssertTrue(FileManager.default.fileExists(atPath: earth.appendingPathComponent(room).path))
        }
        let other = home.appendingPathComponent("Woanders")
        EarthFolderStore.choose(other, defaults: defaults)
        XCTAssertEqual(EarthFolderStore.folder(defaults: defaults).path, other.path)
    }
}
