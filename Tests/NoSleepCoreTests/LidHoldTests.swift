import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct LidHoldTests {
    let lidSwitch = FakeLidSwitch()
    let counter = HoldCounter(name: "local.nosleep.tests.\(UUID().uuidString)")

    private func makeHold(_ command: [String]) -> LidHold {
        LidHold(
            lidSwitch: lidSwitch, helperCommand: command, renewalInterval: 0.05, counter: counter)
    }

    @Test func releaseUnblocksAndDisarmsHelper() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        try hold.hold()
        #expect(lidSwitch.isBlocked)

        hold.release()
        #expect(!lidSwitch.isBlocked)
        #expect(try await !helper.waitForEnd())
    }

    @Test func dockedReleaseLeavesSwitchToHelper() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        try hold.hold()
        lidSwitch.docked = true
        hold.release()
        #expect(lidSwitch.isBlocked)
        #expect(try await helper.waitForEnd())
    }

    @Test func dockedReleaseWithoutHoldStartsHelper() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        lidSwitch.isBlocked = true
        lidSwitch.docked = true
        makeHold(helper.command).release()
        #expect(lidSwitch.isBlocked)
        #expect(try await helper.waitForEnd())
    }

    @Test func failedReleaseLeavesSwitchToHelper() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        try hold.hold()
        lidSwitch.fails = true
        hold.release()
        #expect(try await helper.waitForEnd())
    }

    @Test func holdRenewsSwitchUntilReleased() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        try hold.hold()
        lidSwitch.isBlocked = false
        for _ in 0..<100 where !lidSwitch.isBlocked {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(lidSwitch.isBlocked)

        hold.release()
        try await Task.sleep(for: .milliseconds(200))
        #expect(!lidSwitch.isBlocked)
    }

    @Test func refusedSwitchDisarmsHelper() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        lidSwitch.fails = true
        let hold = makeHold(helper.command)
        #expect(throws: LidSwitchError.unavailable) { try hold.hold() }
        #expect(try await !helper.waitForEnd())
    }

    @Test func missingHelperLeavesSwitchAlone() {
        let hold = makeHold(["/nonexistent"])
        #expect(throws: (any Error).self) { try hold.hold() }
        #expect(!lidSwitch.isBlocked)
    }

    @Test func newHoldPassesHelperOfEarlierOne() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        try hold.hold()
        lidSwitch.docked = true
        hold.release()
        #expect(try await helper.waitForEnd())
        let earlier = try #require(helper.hold)
        #expect(!counter.hasPassed(earlier))

        try hold.hold()
        #expect(counter.hasPassed(earlier))
        hold.release()
    }

    @Test func refusedRenewalEndsHoldAndIsReported() async throws {
        let helper = try StandInHelper()
        defer { helper.remove() }
        let hold = makeHold(helper.command)
        var losses = 0
        hold.onLoss = { losses += 1 }
        try hold.hold()
        lidSwitch.fails = true
        #expect(try await helper.waitForEnd())
        try await Task.sleep(for: .milliseconds(200))
        #expect(losses == 1)
    }
}
