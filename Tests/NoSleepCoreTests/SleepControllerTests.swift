import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct SleepControllerTests {
    let lidBlocker = FakeLidBlocker()
    let idleBlocker = FakeIdleBlocker()
    let defaults = InMemoryDefaults()
    let now = Date(timeIntervalSince1970: 1_000_000)

    func makeController(battery: Int? = nil, hot: Bool = false) -> SleepController {
        SleepController(
            lidBlocker: lidBlocker, idleBlocker: idleBlocker, defaults: defaults
        ) {
            SystemConditions(dischargingBatteryPercent: battery, isOverheating: hot)
        }
    }

    @Test func startAndStopToggleSleep() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        #expect(lidBlocker.isHeld)
        #expect(controller.session != nil)

        controller.stop()
        #expect(!lidBlocker.isHeld)
        #expect(controller.session == nil)
    }

    @Test func timedSessionEndsAtDeadline() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)

        controller.tick(now: now.addingTimeInterval(3599))
        #expect(lidBlocker.isHeld)

        controller.tick(now: now.addingTimeInterval(3600))
        #expect(!lidBlocker.isHeld)
        #expect(controller.session == nil)
    }

    @Test func changingDurationRestartsTimer() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        controller.changeDuration(to: 7200, now: now.addingTimeInterval(1800))

        controller.tick(now: now.addingTimeInterval(8999))
        #expect(lidBlocker.isHeld)
        controller.tick(now: now.addingTimeInterval(9000))
        #expect(!lidBlocker.isHeld)
    }

    @Test func changingDurationWhileOffDoesNotStartSession() {
        let controller = makeController()
        controller.changeDuration(to: 3600, now: now)
        #expect(controller.session == nil)
        #expect(!lidBlocker.isHeld)
    }

    @Test func refusesToStartOnLowBattery() {
        let controller = makeController(battery: 15)
        controller.start(duration: nil, now: now)
        #expect(!lidBlocker.isHeld)
        #expect(controller.session == nil)
        #expect(controller.notice == .notStarted(.lowBattery))
    }

    @Test func screenOptionAppliesDuringSession() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        #expect(!idleBlocker.keepsScreenOn)
        controller.setKeepsScreenOn(true)
        #expect(idleBlocker.keepsScreenOn)
    }

    @Test func optionsPersistAcrossLaunches() {
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(false)
        controller.setKeepsScreenOn(true)

        let relaunched = makeController()
        #expect(!relaunched.staysAwakeWithLidClosed)
        #expect(relaunched.keepsScreenOn)
    }

    @Test(arguments: [
        (28_799, "8h"), (28_740, "7h 59m"), (3600, "1h"), (61, "2m"), (1, "1m"), (-61, "0m"),
    ])
    func remainingLabelRoundsUpToMinute(seconds: Int, label: String) {
        let session = Session(endsAt: now.addingTimeInterval(TimeInterval(seconds)))
        #expect(session.remainingLabel(at: now) == label)
    }

    @Test func refusesToStartWhenOverheating() {
        let controller = makeController(hot: true)
        controller.start(duration: nil, now: now)
        #expect(controller.session == nil)
        #expect(controller.notice == .notStarted(.overheating))
    }

    @Test func screenOptionAppliesFromStart() {
        let controller = makeController()
        controller.setKeepsScreenOn(true)
        #expect(!idleBlocker.isHeld)
        controller.start(duration: nil, now: now)
        #expect(idleBlocker.keepsScreenOn)
    }

    @Test func startAndTickUpdateTheClock() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.lastUpdate == now)
        controller.tick(now: now.addingTimeInterval(30))
        #expect(controller.lastUpdate == now.addingTimeInterval(30))
    }
}
