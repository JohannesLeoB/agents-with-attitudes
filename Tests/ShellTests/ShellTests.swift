import Core
import Design
import Foundation
@testable import Shell
import XCTest

private let directoryJSON = """
{"groups":[
{"id":"communication","titleKey":"group.communication","apps":[{"id":"mail","titleKey":"app.mail","lanes":{"leadingKey":"lane.folders","trailingKey":null}}]},
{"id":"core","titleKey":"group.core","apps":[{"id":"settings","titleKey":"app.settings","lanes":{}}]}
]}
"""

private func loadDirectory() throws -> AppDirectory {
    try AppDirectory(data: Data(directoryJSON.utf8))
}

private let kindJSON = """
{"groups":[
{"id":"communication","titleKey":"group.communication","apps":[{"id":"mail","titleKey":"app.mail","lanes":{"leadingKey":"lane.folders"}}]},
{"id":"workshop","titleKey":"group.workshop","apps":[{"id":"stash","kind":"stash","titleKey":"app.stash","lanes":{"leadingKey":"lead","trailingKey":"trail"}},{"id":"tool","titleKey":"app.tool","lanes":{}}]},
{"id":"core","titleKey":"group.core","apps":[{"id":"settings","titleKey":"app.settings","lanes":{}}]}
]}
"""

private func temporaryFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ShellTests-" + UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

private func area(_ id: String, _ kind: String = "stash", _ title: String) -> AreaRecord {
    AreaRecord(id: id, kind: kind, title: title, mark: AreaRecord.mark(of: title), created: Date(timeIntervalSince1970: 1_800_000_000))
}

@MainActor
private final class FakeUnlock: UnlockPort {
    var touchID = true
    var available = true
    var outcomes: [UnlockMethod: [UnlockOutcome]] = [:]
    private(set) var asked: [UnlockMethod] = []
    private(set) var cancels = 0

    func unlock(_ method: UnlockMethod, reason: String) async -> UnlockOutcome {
        asked.append(method)
        return outcomes[method]?.isEmpty == false ? outcomes[method]!.removeFirst() : .granted
    }

    func cancel() {
        cancels += 1
    }
}

@MainActor
private final class FakeClock {
    var now: TimeInterval = 0
    var waits: [TimeInterval] = []
    var budget = 0
    var idleBudget = 0
}

private let resignedName = Notification.Name("test.resigned")
private let becameName = Notification.Name("test.became")

@MainActor
private func lockState(_ port: FakeUnlock, _ clock: FakeClock, on: Bool = true, pause: LockPause = .oneMinute,
                       center: NotificationCenter = NotificationCenter()) -> LockState {
    LockState(port: port, on: on, pause: pause, reason: "reason", center: center, resigned: resignedName, became: becameName,
              now: { clock.now }) { wait in
        let start = clock.now
        clock.waits.append(wait)
        let idle = wait > LockState.unlockGrace
        guard (idle ? clock.idleBudget : clock.budget) > 0 else { throw CancellationError() }
        if idle { clock.idleBudget -= 1 } else { clock.budget -= 1 }
        clock.now = start + wait
    }
}

final class ShellTests: XCTestCase {
    private let measure = Measure()
    private let screen = ShellValues.previewScreen

    @MainActor
    func testAssistantExcludesMenuAndSnapshotRoundTrips() throws {
        let directory = try loadDirectory()
        let stale = try JSONDecoder().decode(Snapshot.self, from: Data(#"{"currentID":"gone","lanes":{},"blob":{"edge":"top","offset":3}}"#.utf8))
        XCTAssertEqual(DeskState(directory: directory, measure: measure, window: screen, snapshot: stale).currentID, "mail")
    }

    func testDirectoryWithoutKindStillDecodesAndLabelsFallBackToTheKey() throws {
        let directory = try loadDirectory()
        XCTAssertEqual(directory.apps.map(\.id), ["mail", "settings"])
        XCTAssertNil(directory.app("mail")?.kind)
        XCTAssertNil(directory.app("mail")?.title)
        XCTAssertEqual(directory.app("mail")?.label { "<" + $0 + ">" }, "<app.mail>")
        XCTAssertEqual(directory.adding([area("stash-1a2b3c4d", "stash", "Teppichlager")]), directory)
    }

    func testBundledDirectoryMarksTheStashAsKindStash() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/apps.json")
        let directory = try AppDirectory(data: Data(contentsOf: url))
        XCTAssertEqual(directory.entries(kind: "stash").map(\.id), ["stash"])
        XCTAssertEqual(directory.app("stash")?.titleKey, "app.stash")
    }

    func testAddingPlacesUserAreasBehindTheirTemplateWithVerbatimLabels() throws {
        let bundled = try AppDirectory(data: Data(kindJSON.utf8))
        let records = [area("stash-1a2b3c4d", "stash", "Teppichlager"), area("board-00000000", "board", "Moodboard"),
                       area("stash-5e6f7a8b", "stash", "Seifen")]
        let directory = bundled.adding(records)
        XCTAssertEqual(directory.groups.map(\.id), ["communication", "workshop", "core"])
        XCTAssertEqual(directory.groups[1].apps.map(\.id), ["stash", "stash-1a2b3c4d", "stash-5e6f7a8b", "tool"])
        XCTAssertNil(directory.app("board-00000000"))
        let added = try XCTUnwrap(directory.app("stash-1a2b3c4d"))
        XCTAssertEqual(added.kind, "stash")
        XCTAssertEqual(added.titleKey, "app.stash")
        XCTAssertEqual(added.lanes, AppLanes(leadingKey: "lead", trailingKey: "trail"))
        XCTAssertEqual(added.label { _ in "DIY Stash" }, "Teppichlager")
        XCTAssertEqual(directory.entries(kind: "stash").map(\.id), ["stash", "stash-1a2b3c4d", "stash-5e6f7a8b"])
        let hits = directory.menu(matching: "teppich", title: { $0 }).compactMap(\.entry).map(\.id)
        XCTAssertEqual(hits, ["stash-1a2b3c4d"])
        XCTAssertEqual(bundled.adding(records + [area("stash-1a2b3c4d", "stash", "Teppiche")]).app("stash-1a2b3c4d")?.title, "Teppiche")
    }

    func testTitleRecordForABundledAreaOnlyRenamesIt() throws {
        let bundled = try AppDirectory(data: Data(kindJSON.utf8))
        let directory = bundled.adding([area("stash", "stash", "Lager")])
        XCTAssertEqual(directory.apps.map(\.id), bundled.apps.map(\.id))
        let stash = try XCTUnwrap(directory.app("stash"))
        XCTAssertEqual(stash.label { _ in "DIY Stash" }, "Lager")
        XCTAssertEqual(stash.titleKey, "app.stash")
        XCTAssertEqual(stash.kind, "stash")
        XCTAssertEqual(stash.lanes, bundled.app("stash")?.lanes)
    }

    @MainActor
    func testAdoptKeepsTheCurrentAreaAndFallsBackWhenItIsGone() throws {
        let bundled = try AppDirectory(data: Data(kindJSON.utf8))
        let grown = bundled.adding([area("stash-1a2b3c4d", "stash", "Teppichlager")])
        let mail = DeskState(directory: bundled, measure: measure, window: screen)
        var saved: [Snapshot] = []
        mail.onChange = { saved.append($0) }
        mail.adopt(grown)
        XCTAssertEqual(mail.currentID, "mail")
        mail.adopt(bundled)
        XCTAssertEqual(mail.currentID, "mail")
        XCTAssertEqual(saved.count, 2)
        let desk = DeskState(directory: grown, measure: measure, window: screen)
        desk.select("stash-1a2b3c4d")
        XCTAssertEqual(desk.current?.title, "Teppichlager")
        desk.adopt(grown.adding([area("stash-1a2b3c4d", "stash", "Teppiche")]))
        XCTAssertEqual(desk.currentID, "stash-1a2b3c4d")
        XCTAssertEqual(desk.current?.title, "Teppiche")
        desk.adopt(bundled)
        XCTAssertEqual(desk.currentID, "mail")
        let started = DeskState(directory: grown, measure: measure, window: screen, startID: "settings")
        started.select("stash-1a2b3c4d")
        started.adopt(bundled)
        XCTAssertEqual(started.currentID, "settings")
    }

    func testAreaRecordMakesStableUniqueIDs() {
        let record = AreaRecord.make(kind: "stash", title: "Teppich Lager", existing: [])
        XCTAssertTrue(record.id.hasPrefix("stash-"))
        XCTAssertEqual(record.id.count, "stash-".count + 8)
        XCTAssertTrue(record.id.dropFirst("stash-".count).allSatisfy(\.isHexDigit))
        XCTAssertEqual(record.mark, "TL")
        XCTAssertEqual(AreaRecord.mark(of: ""), "?")
        let other = AreaRecord.make(kind: "stash", title: "Seifen", existing: [record])
        XCTAssertNotEqual(other.id, record.id)
    }

    func testAreaStoreRoundTripsAndStartsEmptyWithoutAFile() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AreaStore(folder: folder.appendingPathComponent("alfa_os", isDirectory: true))
        XCTAssertEqual(store.load(), [])
        XCTAssertEqual(store.retired(), [])
        XCTAssertEqual(store.areasFolder.lastPathComponent, "areas")
        let records = [area("stash-1a2b3c4d", "stash", "Teppichlager"), AreaRecord.make(kind: "stash", title: "Seifen", existing: [])]
        XCTAssertTrue(store.save(records))
        XCTAssertEqual(AreaStore(folder: store.folder).load(), records)
        XCTAssertTrue(store.save(retired: ["stash-00000000"]))
        XCTAssertEqual(store.load(), records)
        XCTAssertEqual(store.retired(), ["stash-00000000"])
        XCTAssertTrue(store.save(Array(records.prefix(1))))
        XCTAssertEqual(store.load(), Array(records.prefix(1)))
        XCTAssertEqual(store.retired(), ["stash-00000000"])
        let text = try String(contentsOf: store.url, encoding: .utf8)
        XCTAssertTrue(text.contains("\"created\" : \"2027-01-15T08:00:00Z\""))
        let names = try FileManager.default.contentsOfDirectory(atPath: store.folder.path)
        XCTAssertEqual(names, ["areas.json"])
    }

    func testAreaStoreBacksUpABrokenFileBeforeWriting() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AreaStore(folder: folder)
        let broken = Data(#"{"areas":[{"id":"stash-1a2b3c4d","kind":"stash""#.utf8)
        try broken.write(to: store.url)
        XCTAssertEqual(store.load(), [])
        XCTAssertEqual(try Data(contentsOf: store.url), broken)
        let record = area("stash-5e6f7a8b", "stash", "Seifen")
        XCTAssertTrue(store.save([record]))
        XCTAssertEqual(store.load(), [record])
        let backups = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("areas.json.kaputt-") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(try XCTUnwrap(backups.first))), broken)
    }

    func testAreaStoreKeepsGoodRecordsAndBacksUpWhenOneRecordIsBroken() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AreaStore(folder: folder)
        let mixed = Data(#"{"areas":[{"id":"stash-1a2b3c4d","kind":"stash","title":"Lager","mark":"L","created":"2027-01-15T08:00:00Z"},{"id":"stash-5e6f7a8b"}]}"#.utf8)
        try mixed.write(to: store.url)
        XCTAssertEqual(store.load().map(\.id), ["stash-1a2b3c4d"])
        XCTAssertTrue(store.save(store.load()))
        let backups = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("areas.json.kaputt-") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(try XCTUnwrap(backups.first))), mixed)
        XCTAssertTrue(store.save(store.load()))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("areas.json.kaputt-") }.count, 1)
    }

    @MainActor
    func testLockLocksAtLaunchOnlyWhenSwitchedOn() {
        let port = FakeUnlock()
        let shut = lockState(port, FakeClock(), on: true)
        shut.launch()
        XCTAssertEqual(shut.phase, .locked)
        XCTAssertTrue(shut.touchID)
        XCTAssertNil(shut.timer)
        let free = lockState(port, FakeClock(), on: false)
        free.launch()
        XCTAssertEqual(free.phase, .open)
        XCTAssertNil(free.timer)
    }

    @MainActor
    func testLockLocksOnlyAfterTheIdleTimeAndEachInputRestartsIt() {
        let clock = FakeClock()
        let state = lockState(FakeUnlock(), clock, pause: .oneMinute)
        clock.now = 59
        state.touch()
        XCTAssertEqual(state.phase, .open)
        clock.now = 118
        state.touch()
        XCTAssertEqual(state.phase, .open)
        clock.now = 178
        state.touch()
        XCTAssertEqual(state.phase, .locked)
        clock.now = 10_000
        state.touch()
        XCTAssertEqual(state.phase, .locked)
    }

    @MainActor
    func testLockFirstInputAfterALongSleepLocksInsteadOfRestartingTheTimer() {
        let clock = FakeClock()
        let state = lockState(FakeUnlock(), clock, pause: .fifteenMinutes)
        clock.now = 899
        state.touch()
        XCTAssertEqual(state.phase, .open)
        clock.now = 899 + 8 * 3600
        state.touch()
        XCTAssertEqual(state.phase, .locked)
    }

    @MainActor
    func testLockLocksWhenTheAppLeavesOnlyForTheImmediateChoice() {
        let waiting = lockState(FakeUnlock(), FakeClock(), on: false, pause: .oneMinute)
        waiting.configure(on: true, pause: .oneMinute)
        waiting.resign()
        XCTAssertEqual(waiting.phase, .open)
        waiting.configure(on: true, pause: .immediately)
        XCTAssertNotNil(waiting.timer)
        waiting.resign()
        XCTAssertEqual(waiting.phase, .locked)
    }

    @MainActor
    func testLockStillLocksWhenTheAppReallyStaysAwayAfterUnlocking() async {
        let center = NotificationCenter()
        let clock = FakeClock()
        clock.budget = 1
        let state = lockState(FakeUnlock(), clock, on: true, pause: .immediately, center: center)
        state.launch()
        state.useTouchID()
        await state.pending?.value
        center.post(name: resignedName, object: nil)
        XCTAssertEqual(state.phase, .open)
        await state.leaving?.value
        XCTAssertEqual(state.phase, .locked)
        XCTAssertEqual(clock.waits.filter { $0 <= LockState.unlockGrace }, [LockState.unlockGrace])
        state.useTouchID()
        await state.pending?.value
        clock.now += LockState.unlockGrace + 1
        center.post(name: resignedName, object: nil)
        XCTAssertEqual(state.phase, .locked)
    }

    @MainActor
    func testLockTouchIDUnlocksAndRearms() async {
        let port = FakeUnlock()
        let state = lockState(port, FakeClock())
        state.launch()
        state.useTouchID()
        XCTAssertEqual(state.phase, .touchID)
        state.useTouchID()
        await state.pending?.value
        XCTAssertEqual(state.phase, .open)
        XCTAssertEqual(port.asked, [.touchID])
        XCTAssertNotNil(state.timer)
    }

    @MainActor
    func testLockNeverEngagesWhereTheDeviceCannotAuthenticateTheOwner() async {
        let port = FakeUnlock()
        port.available = false
        let center = NotificationCenter()
        let clock = FakeClock()
        let state = lockState(port, clock, on: true, pause: .immediately, center: center)
        XCTAssertFalse(state.available)
        state.launch()
        XCTAssertEqual(state.phase, .open)
        state.resign()
        XCTAssertEqual(state.phase, .open)
        XCTAssertNil(state.timer)
        XCTAssertEqual(clock.waits, [])
        let timed = lockState(port, clock, on: true, pause: .oneMinute, center: center)
        timed.launch()
        XCTAssertEqual(timed.phase, .open)
        XCTAssertNil(timed.timer)
        clock.now = 3600
        timed.touch()
        XCTAssertEqual(timed.phase, .open)
        XCTAssertNil(timed.timer)
        XCTAssertEqual(clock.waits, [])
        port.available = true
        clock.now = 7200
        center.post(name: becameName, object: nil)
        XCTAssertTrue(state.available)
        XCTAssertTrue(timed.available)
        XCTAssertEqual(state.phase, .locked)
        XCTAssertEqual(timed.phase, .locked)
    }

    @MainActor
    func testLockOpensWhenThePasswordCheckReportsNoPasscodeAndStaysShutOtherwise() async {
        let port = FakeUnlock()
        port.outcomes = [.password: [.unavailable, .unavailable]]
        let state = lockState(port, FakeClock())
        state.launch()
        state.usePassword()
        await state.pending?.value
        XCTAssertEqual(state.phase, .locked)
        XCTAssertTrue(state.available)
        port.available = false
        state.usePassword()
        await state.pending?.value
        XCTAssertEqual(state.phase, .open)
        XCTAssertFalse(state.available)
    }

    @MainActor
    func testLockIgnoresTheAnswerOfACancelledCheck() async {
        let port = FakeUnlock()
        port.outcomes = [.touchID: [.granted], .password: [.refused, .granted]]
        let state = lockState(port, FakeClock())
        state.launch()
        state.useTouchID()
        let touch = state.pending
        state.usePassword()
        XCTAssertEqual(port.cancels, 1)
        let password = state.pending
        await touch?.value
        await password?.value
        XCTAssertEqual(state.phase, .passwordWrong)
        state.usePassword()
        let second = state.pending
        state.backToTouchID()
        XCTAssertEqual(port.cancels, 2)
        await second?.value
        XCTAssertEqual(state.phase, .locked)
        XCTAssertNil(state.pending)
    }
}
