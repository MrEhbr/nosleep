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
            sleepSwitch: sleepSwitch, idleBlocker: idleBlocker, defaults: defaults
        ) {
            conditions
        }
        var reasons: [StopReason?] = []
        controller.onAutomaticStop = { reasons.append($0) }
        controller.start(duration: nil, now: now)

        conditions = SystemConditions(dischargingBatteryPercent: battery, isOverheating: hot)
        controller.tick(now: now)
        #expect(sleepSwitch.isDisabled == (reason == nil))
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
    }

    @Test func failedStopKeepsSessionAndRetries() {
        let controller = makeController()
        controller.start(duration: 60, now: now)
        sleepSwitch.error = .commandFailed
        controller.tick(now: now.addingTimeInterval(60))
        #expect(controller.session != nil)

        sleepSwitch.error = nil
        controller.tick(now: now.addingTimeInterval(90))
        #expect(controller.session == nil)
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func nextLaunchRestoresSleepAfterCrash() {
        makeController().start(duration: nil, now: now)
        #expect(sleepSwitch.isDisabled)

        makeController().restoreAfterCrash()
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func launchLeavesSleepSettingFromOtherToolsAlone() {
        sleepSwitch.isDisabled = true
        makeController().restoreAfterCrash()
        #expect(sleepSwitch.isDisabled)
    }

    @Test func launchReportsRestoreAfterCrash() {
        makeController().start(duration: nil, now: now)
        let relaunched = makeController()
        relaunched.launch()
        #expect(relaunched.notice == .restoredAfterCrash)
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func failedManualStopIsRetriedByTick() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.stop()
        controller.tick(now: now)
        #expect(controller.session != nil)
        #expect(controller.notice == .stillBlocked)

        sleepSwitch.error = nil
        controller.tick(now: now)
        #expect(controller.session == nil)
        #expect(!sleepSwitch.isDisabled)
        #expect(!idleBlocker.isHeld)
    }

    @Test func ignoredSettingWithFailedRestoreKeepsStoppableSession() {
        sleepSwitch.disableError = .notApplied
        sleepSwitch.restoreError = .notApplied
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.session != nil)
        #expect(controller.notice == .stillBlocked)

        sleepSwitch.restoreError = nil
        controller.stop()
        #expect(controller.session == nil)
    }

    @Test func enablingLidModeDuringPendingRestoreKeepsRetrying() {
        makeController().start(duration: nil, now: now)
        defaults.set(false, forKey: SleepController.lidClosedKey)
        sleepSwitch.error = .commandFailed
        let relaunched = makeController()
        relaunched.launch()
        relaunched.setStaysAwakeWithLidClosed(true)
        relaunched.tick(now: now)
        #expect(relaunched.session != nil)
        #expect(relaunched.notice == .stillBlocked)
        #expect(defaults.bool(forKey: SleepController.needsRestoreKey))

        sleepSwitch.error = nil
        relaunched.tick(now: now)
        #expect(relaunched.session == nil)
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func disablingLidModeFinishesPendingStop() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.stop()
        #expect(!controller.isPermitted)

        sleepSwitch.error = nil
        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.session == nil)
        #expect(!idleBlocker.isHeld)
        #expect(!sleepSwitch.isDisabled)
        #expect(!controller.staysAwakeWithLidClosed)
    }

    @Test func failedStartIsRolledBackByTick() {
        sleepSwitch.disableError = .notApplied
        sleepSwitch.restoreError = .notApplied
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.session != nil)

        sleepSwitch.restoreError = nil
        controller.tick(now: now)
        #expect(controller.session == nil)
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func reasonSurvivesFailedStop() {
        let (controller, reasons) = makeReportingController()
        controller.start(duration: nil, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.stop(notice: .turnedOff(.unplugged))
        #expect(reasons.values.isEmpty)

        sleepSwitch.restoreError = nil
        controller.tick(now: now)
        #expect(controller.notice == .turnedOff(.unplugged))
        #expect(reasons.values == [.unplugged])
    }

    @Test func reasonSurvivesOutsideRestore() {
        let (controller, reasons) = makeReportingController()
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.tick(now: now.addingTimeInterval(60))

        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(controller.session == nil)
        #expect(reasons.values == [.timerEnded])
    }

    @Test func reasonIsReportedWhenGrantingPermissionFinishesStop() {
        let (controller, reasons) = makeReportingController()
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.tick(now: now.addingTimeInterval(60))

        sleepSwitch.restoreError = nil
        controller.permissionPromptFinished(granted: true)
        #expect(controller.notice == .permissionGranted)
        #expect(reasons.values == [.timerEnded])
    }

    @Test func failedManualStopIsNotReportedAsTimerEnd() {
        let (controller, reasons) = makeReportingController()
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.stop()

        sleepSwitch.restoreError = nil
        controller.tick(now: now.addingTimeInterval(120))
        #expect(controller.session == nil)
        #expect(controller.notice == nil)
        #expect(reasons.values.isEmpty)
    }

    @Test func failedAutomaticStopIsReportedOnce() {
        let (controller, reasons) = makeReportingController()
        let failures = Reasons()
        controller.onFailedStop = { failures.values.append($0) }
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.tick(now: now.addingTimeInterval(60))
        controller.tick(now: now.addingTimeInterval(90))
        #expect(failures.values == [.timerEnded])
        #expect(controller.isStopPending)

        sleepSwitch.restoreError = nil
        controller.tick(now: now.addingTimeInterval(120))
        #expect(failures.values == [.timerEnded])
        #expect(reasons.values == [.timerEnded])
        #expect(!controller.isStopPending)
    }

    @Test func failedManualStopIsNotReported() {
        let controller = makeController()
        let failures = Reasons()
        controller.onFailedStop = { failures.values.append($0) }
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = .commandFailed
        controller.stop()
        controller.tick(now: now.addingTimeInterval(60))
        #expect(controller.isStopPending)
        #expect(failures.values.isEmpty)
    }

    @Test func crashRestoreStaysReportedWhenSessionStartsAtLaunch() {
        makeController().start(duration: nil, now: now)
        let relaunched = makeController()
        relaunched.launch()
        relaunched.start(duration: nil, now: now)
        #expect(relaunched.session != nil)
        #expect(relaunched.notice == .restoredAfterCrash)
    }

    @Test func restoreFlagIsSavedBeforeSleepIsDisabled() {
        var wasSaved = false
        sleepSwitch.beforeSwitch = {
            wasSaved = defaults.bool(forKey: SleepController.needsRestoreKey)
        }
        makeController().start(duration: nil, now: now)
        #expect(wasSaved)
    }

    @Test func restoreFlagIsClearedWhenSleepWasNotDisabled() {
        sleepSwitch.error = .commandFailed
        makeController().start(duration: nil, now: now)
        #expect(!defaults.bool(forKey: SleepController.needsRestoreKey))
    }

    @Test func restoreFlagIsClearedAfterOutsideRestore() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        #expect(defaults.bool(forKey: SleepController.needsRestoreKey))
        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(!defaults.bool(forKey: SleepController.needsRestoreKey))
    }

    @Test func failedStartDoesNotRepeatOldStopReason() {
        let (controller, reasons) = makeReportingController()
        controller.start(duration: 60, now: now)
        controller.tick(now: now.addingTimeInterval(60))

        sleepSwitch.disableError = .notApplied
        sleepSwitch.restoreError = .notApplied
        controller.start(duration: 60, now: now)
        sleepSwitch.restoreError = nil
        controller.tick(now: now)
        #expect(controller.session == nil)
        #expect(reasons.values == [.timerEnded])
    }
}
