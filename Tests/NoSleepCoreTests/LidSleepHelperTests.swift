import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct LidSleepHelperTests {
    let lidSwitch = FakeLidSwitch()
    let counter = HoldCounter(name: "local.nosleep.tests.\(UUID().uuidString)")

    init() {
        lidSwitch.isBlocked = true
        counter.advance()
    }

    /// Runs the helper until it returns, calling `onPause` with the number of each pause.
    private func run(input: String = "", hold: UInt64? = nil, onPause: (Int) -> Void) throws {
        let pipe = Pipe()
        try pipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
        try pipe.fileHandleForWriting.close()
        var pauses = 0
        LidSleepHelper.run(
            for: hold ?? counter.value, input: pipe.fileHandleForReading, lidSwitch: lidSwitch,
            counter: counter
        ) {
            pauses += 1
            onPause(pauses)
        }
    }

    @Test func unblocksAtOnceWhenUndocked() throws {
        try run { _ in Issue.record("Paused") }
        #expect(!lidSwitch.isBlocked)
    }

    @Test func disarmedHelperLeavesSwitchAlone() throws {
        try run(input: "x") { _ in Issue.record("Paused") }
        #expect(lidSwitch.isBlocked)
    }

    @Test func waitsUntilMacStaysUndocked() throws {
        lidSwitch.docked = true
        var unblockedAfter = 0
        try run { pause in
            #expect(lidSwitch.isBlocked)
            unblockedAfter = pause
            lidSwitch.docked = pause < 3 || pause == 6
        }
        #expect(!lidSwitch.isBlocked)
        #expect(unblockedAfter == 6 + LidSleepHelper.checksAfterUndocking)
    }

    @Test func newerHoldEndsWaiting() throws {
        lidSwitch.docked = true
        try run { pause in
            #expect(pause <= 2)
            if pause == 2 { counter.advance() }
            if pause > 2 { lidSwitch.docked = false }
        }
        #expect(lidSwitch.isBlocked)
    }

    @Test func holdStartedBeforeHelperIsReadyIsNoticed() throws {
        let earlier = counter.value
        counter.advance()
        try run(hold: earlier) { _ in Issue.record("Paused") }
        #expect(lidSwitch.isBlocked)
    }

    @Test func unblocksWhenAppExitedBeforeHelperWasReady() throws {
        let fresh = HoldCounter(name: "local.nosleep.tests.\(UUID().uuidString)")
        #expect(!fresh.hasPassed(counter.value))
    }

    @Test func retriesRefusedSwitch() throws {
        lidSwitch.fails = true
        try run { _ in lidSwitch.fails = false }
        #expect(!lidSwitch.isBlocked)
    }
}
