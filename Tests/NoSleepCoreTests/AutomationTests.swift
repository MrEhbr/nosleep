import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct AutomationTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let preferences = Preferences(defaults: InMemoryDefaults())

    private final class Power {
        var battery: Int?
        init(battery: Int?) { self.battery = battery }
    }

    private func make(battery: Int?) -> (Automation, SleepController, Power) {
        let power = Power(battery: battery)
        let controller = SleepController(
            lidBlocker: FakeLidBlocker(), idleBlocker: FakeIdleBlocker(),
            defaults: InMemoryDefaults()
        ) {
            SystemConditions(dischargingBatteryPercent: power.battery, isOverheating: false)
        }
        let automation = Automation(
            controller: controller, preferences: preferences, duration: { 3600 })
        return (automation, controller, power)
    }

    @Test(arguments: [true, false])
    func launchStartsOnlyWhenEnabled(enabled: Bool) {
        preferences.turnsOnAtLaunch = enabled
        let (automation, controller, _) = make(battery: 80)
        automation.launch(now: now)
        #expect(controller.session?.endsAt == (enabled ? now.addingTimeInterval(3600) : nil))
    }

    @Test(arguments: [true, false])
    func pluggingInStartsOnlyWhenEnabled(enabled: Bool) {
        preferences.turnsOnWhenPluggedIn = enabled
        let (automation, controller, power) = make(battery: 80)
        automation.checkPower(now: now)
        #expect(controller.session == nil)

        power.battery = nil
        automation.checkPower(now: now)
        #expect((controller.session != nil) == enabled)
    }

    @Test(arguments: [true, false])
    func unpluggingStopsOnlyWhenEnabled(enabled: Bool) {
        preferences.turnsOffWhenUnplugged = enabled
        let (automation, controller, power) = make(battery: nil)
        controller.start(duration: nil, now: now)

        power.battery = 80
        automation.checkPower(now: now)
        #expect((controller.session == nil) == enabled)
        #expect(controller.notice == (enabled ? .turnedOff(.unplugged) : nil))
    }

    @Test func pluggingInKeepsRunningTimer() {
        preferences.turnsOnWhenPluggedIn = true
        let (automation, controller, power) = make(battery: 80)
        controller.start(duration: 60, now: now)
        power.battery = nil
        automation.checkPower(now: now.addingTimeInterval(30))
        #expect(controller.session?.endsAt == now.addingTimeInterval(60))
    }

    @Test func sessionTurnedOffWhilePluggedInStaysOff() {
        preferences.turnsOnWhenPluggedIn = true
        let (automation, controller, power) = make(battery: 80)
        power.battery = nil
        automation.checkPower(now: now)
        controller.stop()
        automation.checkPower(now: now)
        #expect(controller.session == nil)
    }

    @Test func sessionStartedOnBatteryIsNotStopped() {
        preferences.turnsOffWhenUnplugged = true
        let (automation, controller, _) = make(battery: 80)
        controller.start(duration: nil, now: now)
        automation.checkPower(now: now)
        #expect(controller.session != nil)
    }
}
