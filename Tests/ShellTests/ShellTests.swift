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
