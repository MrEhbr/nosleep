import Foundation
import Testing

@testable import NoSleepCore

extension SleepControllerTests {
    @Test(
        arguments: [
            (21, false, nil), (20, false, .lowBattery), (nil, false, nil),
            (nil, true, .overheating),
        ] as [(Int?, Bool, StopReason?)])
    func conditionsEndSession(battery: Int?, hot: Bool, reason: StopReason?) {
        var conditions = SystemConditions(dischargingBatteryPercent: 80, isOverheating: false)
        let controller = SleepController(
            lidBlocker: lidBlocker, idleBlocker: idleBlocker, defaults: defaults
        ) {
            conditions
        }
        var reasons: [StopReason?] = []
        controller.onAutomaticStop = { reasons.append($0) }
        controller.start(duration: nil, now: now)

        conditions = SystemConditions(dischargingBatteryPercent: battery, isOverheating: hot)
        controller.tick(now: now)
        #expect(lidBlocker.isHeld == (reason == nil))
        #expect(idleBlocker.isHeld == (reason == nil))
        #expect(reasons == (reason == nil ? [] : [reason]))
    }

    @Test func onlyAutomaticStopsAreReported() {
        let controller = makeController()
        var reasons: [StopReason] = []
        controller.onAutomaticStop = { reasons.append($0) }
        controller.start(duration: 60, now: now)
        controller.stop()
        #expect(reasons.isEmpty)

        controller.start(duration: 60, now: now)
        controller.tick(now: now.addingTimeInterval(60))
        #expect(reasons == [.timerEnded])
        #expect(controller.notice == .turnedOff(.timerEnded))
    }

    @Test func launchRestoresSleepAfterCrash() {
        makeController().start(duration: nil, now: now)
        #expect(lidBlocker.isHeld)

        let relaunched = makeController()
        relaunched.launch()
        #expect(!lidBlocker.isHeld)
        #expect(relaunched.session == nil)
        #expect(relaunched.notice == .quitUnexpectedly)
        #expect(!defaults.bool(forKey: SleepController.needsRestoreKey))
    }

    @Test func launchAfterNormalQuitLeavesLidSwitchAlone() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        controller.stop()
        lidBlocker.isHeld = true

        let relaunched = makeController()
        relaunched.launch()
        #expect(lidBlocker.isHeld)
        #expect(relaunched.notice == nil)
    }

    @Test func crashRestoreStaysReportedWhenSessionStartsAtLaunch() {
        makeController().start(duration: nil, now: now)
        let relaunched = makeController()
        relaunched.launch()
        relaunched.start(duration: nil, now: now)
        #expect(relaunched.session != nil)
        #expect(relaunched.notice == .quitUnexpectedly)
    }

    @Test func restoreFlagIsSavedBeforeLidSleepIsBlocked() {
        var wasSaved = false
        lidBlocker.beforeHold = {
            wasSaved = defaults.bool(forKey: SleepController.needsRestoreKey)
        }
        makeController().start(duration: nil, now: now)
        #expect(wasSaved)
    }

    @Test func restoreFlagIsClearedWhenLidSleepWasNotBlocked() {
        lidBlocker.fails = true
        makeController().start(duration: nil, now: now)
        #expect(!defaults.bool(forKey: SleepController.needsRestoreKey))
    }
}
