import Foundation
import XCTest
@testable import Core

final class CoreTests: XCTestCase {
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

    func testPlaceholdersAreFilledInOnePassOverTheTemplate() {
        XCTAssertEqual(PlaceholderEngine.fill("{1} / {2}", ["{2}", "b"]), "{2} / b")
        XCTAssertEqual(PlaceholderEngine.fill("{2}{1}{2}", ["a", "{1}"]), "{1}a{1}")
        XCTAssertEqual(PlaceholderEngine.fill("{1}", ["{1}"]), "{1}")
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
}

final class GaitTests: XCTestCase {
    func testPresetsRoundTripAndAChangedSwitchIsOwn() throws {
        for preset in GaitPreset.allCases {
            XCTAssertEqual(GaitEngine.preset(of: GaitEngine.gait(for: preset)), preset)
            XCTAssertTrue(GaitEngine.gait(for: preset).drag)
        }
        var own = Gait.sober
        own.gallery = true
        XCTAssertNil(GaitEngine.preset(of: own))
        let data = try JSONEncoder().encode(own)
        XCTAssertEqual(try JSONDecoder().decode(Gait.self, from: data), own)
    }

    func testAStoredGaitWithFewerSwitchesFillsTheRestFromPlayful() throws {
        let stored = try JSONDecoder().decode(Gait.self, from: Data(#"{"tempo":"brisk","motion":"unbekannt"}"#.utf8))
        var expected = Gait.playful
        expected.tempo = .brisk
        XCTAssertEqual(stored, expected)
    }
}
