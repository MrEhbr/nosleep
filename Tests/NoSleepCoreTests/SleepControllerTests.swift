import Foundation
import Testing

@testable import NoSleepCore

@MainActor
private final class FakeSwitch: SleepSwitch {
    var isDisabled = false
    var error: SleepSwitchError?
    var disableError: SleepSwitchError?
    var restoreError: SleepSwitchError?
    var wasRelinquished = false
    var duringSwitch: (() -> Void)?

    func setSleepDisabled(_ disabled: Bool) throws {
        duringSwitch?()
        if let error { throw error }
        if !disabled, let restoreError { throw restoreError }
        if disabled, let disableError { throw disableError }
        isDisabled = disabled
    }

    func isSleepDisabled() -> Bool? { isDisabled }
    func hasPermission() -> Bool { error != .commandFailed }
    func relinquish() { wasRelinquished = true }
}

@MainActor
private final class FakeIdleBlocker: IdleSleepBlocker {
    var isHeld = false
    var keepsScreenOn = false

    func hold(keepScreenOn: Bool) {
        isHeld = true
        keepsScreenOn = keepScreenOn
    }

    func release() { isHeld = false }
}

@MainActor
struct SleepControllerTests {
    private let sleepSwitch = FakeSwitch()
    private let idleBlocker = FakeIdleBlocker()
    private let defaults = InMemoryDefaults()
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func makeController(battery: Int? = nil, hot: Bool = false) -> SleepController {
        SleepController(
            sleepSwitch: sleepSwitch, idleBlocker: idleBlocker, defaults: defaults
        ) {
            SystemConditions(dischargingBatteryPercent: battery, isOverheating: hot)
        }
    }

    @Test func startAndStopToggleSleep() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        #expect(sleepSwitch.isDisabled)
        #expect(controller.session != nil)

        controller.stop()
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.session == nil)
    }

    @Test func timedSessionEndsAtDeadline() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)

        controller.tick(now: now.addingTimeInterval(3599))
        #expect(sleepSwitch.isDisabled)

        controller.tick(now: now.addingTimeInterval(3600))
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.session == nil)
    }

    @Test func changingDurationRestartsTimer() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        controller.changeDuration(to: 7200, now: now.addingTimeInterval(1800))

        controller.tick(now: now.addingTimeInterval(8999))
        #expect(sleepSwitch.isDisabled)
        controller.tick(now: now.addingTimeInterval(9000))
        #expect(!sleepSwitch.isDisabled)
    }

    @Test func changingDurationWhileOffDoesNotStartSession() {
        let controller = makeController()
        controller.changeDuration(to: 3600, now: now)
        #expect(controller.session == nil)
        #expect(!sleepSwitch.isDisabled)
    }

    @Test(arguments: [
        (21, false, false), (20, false, true), (nil, false, false), (nil, true, true),
    ])
    func conditionsEndSession(battery: Int?, hot: Bool, stops: Bool) {
        var conditions = SystemConditions(dischargingBatteryPercent: 80, isOverheating: false)
        let controller = SleepController(
            sleepSwitch: sleepSwitch, idleBlocker: idleBlocker, defaults: defaults
        ) {
            conditions
        }
        controller.start(duration: nil, now: now)

        conditions = SystemConditions(dischargingBatteryPercent: battery, isOverheating: hot)
        controller.tick(now: now)
        #expect(sleepSwitch.isDisabled == !stops)
    }

    @Test func refusesToStartOnLowBattery() {
        let controller = makeController(battery: 15)
        controller.start(duration: nil, now: now)
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.session == nil)
        #expect(controller.notice != nil)
    }

    @Test func failedStartLeavesNoSession() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.start(duration: nil, now: now)
        #expect(controller.session == nil)
        #expect(controller.notice != nil)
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

    @Test func lidOptionOffNeverTouchesSleepSetting() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(false)
        controller.start(duration: nil, now: now)
        #expect(controller.session != nil)
        #expect(controller.notice == nil)
        #expect(idleBlocker.isHeld)

        controller.stop()
        #expect(controller.session == nil)
        #expect(!idleBlocker.isHeld)
    }

    @Test func lidOptionAppliesDuringSession() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        controller.setStaysAwakeWithLidClosed(false)
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.session != nil)

        controller.setStaysAwakeWithLidClosed(true)
        #expect(sleepSwitch.isDisabled)
    }

    @Test func lidOptionStaysOffWithoutPermission() {
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(false)
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.setStaysAwakeWithLidClosed(true)
        #expect(!controller.staysAwakeWithLidClosed)
        #expect(controller.notice == .needsPermission)
        #expect(controller.session != nil)
    }

    @Test func failedLidRestoreKeepsOptionOn() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.staysAwakeWithLidClosed)
        #expect(controller.notice == .stillBlocked)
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
        (28_799, "8h"), (28_740, "7h 59m"), (3600, "1h"), (61, "2m"), (1, "1m"), (-5, "0m"),
    ])
    func remainingLabelRoundsUpToMinute(seconds: Int, label: String) {
        let session = Session(endsAt: now.addingTimeInterval(TimeInterval(seconds)))
        #expect(session.remainingLabel(at: now) == label)
    }

    @Test func outsideRestoreTurnsLidModeOffButKeepsSession() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        sleepSwitch.isDisabled = false
        controller.tick(now: now)
        #expect(!controller.staysAwakeWithLidClosed)
        #expect(controller.notice == .lidModeEndedOutside)
        #expect(controller.session != nil)
        #expect(idleBlocker.isHeld)
        #expect(sleepSwitch.wasRelinquished)
    }

    @Test func outsideDisableIsReportedAndCanBeRestored() {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        controller.sync()
        #expect(controller.notice == .sleepDisabledOutside)
        #expect(sleepSwitch.isDisabled)

        controller.restoreNormalSleep()
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.notice == nil)
    }

    @Test func dismissedOutsideDisableReturnsOnlyAfterReset() {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        controller.sync()
        controller.dismissNotice()
        controller.sync()
        #expect(controller.notice == nil)

        sleepSwitch.isDisabled = false
        controller.sync()
        sleepSwitch.isDisabled = true
        controller.sync()
        #expect(controller.notice == .sleepDisabledOutside)
    }

    @Test func outsideDisableNoticeClearsItself() {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        controller.sync()
        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(controller.notice == nil)
    }

    @Test func outsideRestoreCompletesFailedStop() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.stop()
        #expect(controller.session != nil)

        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(controller.session == nil)
        #expect(controller.staysAwakeWithLidClosed)
        #expect(!idleBlocker.isHeld)
    }

    @Test func tickDuringOwnChangeIsNotMistakenForOutsideChange() {
        let controller = makeController()
        sleepSwitch.duringSwitch = { controller.tick(now: now) }
        controller.start(duration: nil, now: now)
        #expect(controller.notice == nil)
        #expect(controller.staysAwakeWithLidClosed)

        controller.stop()
        #expect(controller.notice == nil)
        #expect(controller.session == nil)
    }

    @Test func lidOptionWarnsWithoutPermissionWhileOff() {
        let controller = makeController()
        sleepSwitch.error = .commandFailed
        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.notice == nil)

        controller.setStaysAwakeWithLidClosed(true)
        #expect(controller.notice == .needsPermission)
        #expect(controller.staysAwakeWithLidClosed)

        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.notice == nil)
    }

    @Test func removedPermissionWarnsOnlyWithLidOptionOn() {
        let controller = makeController()
        sleepSwitch.error = .commandFailed
        controller.checkPermission()
        #expect(controller.notice == .needsPermission)

        controller.setStaysAwakeWithLidClosed(false)
        controller.checkPermission()
        #expect(controller.notice == nil)
    }

    @Test func permissionCheckIsSilentWhenAllowed() {
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(true)
        #expect(controller.notice == nil)
        #expect(controller.isPermitted)
    }

    @Test(arguments: [
        (true, false, Notice.needsPermission), (false, false, nil), (true, true, nil),
    ])
    func launchWarnsWhenLidOptionLacksPermission(lid: Bool, allowed: Bool, notice: Notice?) {
        defaults.set(lid, forKey: SleepController.lidClosedKey)
        sleepSwitch.error = allowed ? nil : .commandFailed
        let controller = makeController()
        controller.launch()
        #expect(controller.notice == notice)
        #expect(controller.session == nil)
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

    @Test func grantingPermissionFinishesFailedCrashRestore() {
        makeController().start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        let relaunched = makeController()
        relaunched.launch()
        #expect(relaunched.notice == .stillBlocked)

        sleepSwitch.error = nil
        relaunched.permissionPromptFinished(granted: true)
        #expect(relaunched.session == nil)
        #expect(!sleepSwitch.isDisabled)
        #expect(relaunched.notice == .permissionGranted)
    }

    @Test func outsideRestoreAffectsOnlyCurrentSession() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(!controller.staysAwakeWithLidClosed)

        controller.stop()
        #expect(controller.staysAwakeWithLidClosed)
        #expect(makeController().staysAwakeWithLidClosed)
    }

    @Test func lidOptionChangedDuringSessionIsKeptAfterwards() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        controller.setStaysAwakeWithLidClosed(false)
        controller.stop()
        #expect(!controller.staysAwakeWithLidClosed)
    }

    @Test func ignoredSettingEndsStart() {
        sleepSwitch.disableError = .notApplied
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.session == nil)
        #expect(controller.notice == .settingIgnored)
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

    @Test(arguments: [
        (SleepSwitchError.commandFailed, Notice.stillBlocked), (.notApplied, .settingIgnored),
    ])
    func failedOutsideRestoreNamesTheCause(error: SleepSwitchError, notice: Notice) {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        sleepSwitch.restoreError = error
        controller.restoreNormalSleep()
        #expect(controller.notice == notice)
        #expect(sleepSwitch.isDisabled)
    }

    @Test func cancelledPromptKeepsPermissionWarning() {
        let controller = makeController()
        controller.permissionPromptFinished(granted: false)
        #expect(controller.notice == .permissionNotChanged)

        sleepSwitch.error = .commandFailed
        controller.checkPermission()
        controller.permissionPromptFinished(granted: false)
        #expect(controller.notice == .needsPermission)
        #expect(!controller.isPermitted)
    }

    @Test func refusesToStartWhenOverheating() {
        let controller = makeController(hot: true)
        controller.start(duration: nil, now: now)
        #expect(controller.session == nil)
        #expect(controller.notice == .notStarted(.overheating))
    }

    @Test func decliningPermissionAllowsStartingWithoutLidMode() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.launch()
        #expect(controller.notice == .needsPermission)

        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.notice == nil)
        controller.start(duration: nil, now: now)
        #expect(controller.session != nil)
        #expect(idleBlocker.isHeld)
        #expect(controller.notice == nil)
    }

    @Test func decliningPermissionDuringSessionKeepsSession() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(false)
        controller.start(duration: nil, now: now)
        controller.setStaysAwakeWithLidClosed(true)
        #expect(controller.notice == .needsPermission)

        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.notice == nil)
        #expect(controller.session != nil)
        #expect(idleBlocker.isHeld)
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

    @Test func launchWarnsAboutPermissionAfterOutsideRestore() {
        makeController().start(duration: nil, now: now)
        sleepSwitch.isDisabled = false
        sleepSwitch.error = .commandFailed
        let relaunched = makeController()
        relaunched.launch()
        #expect(relaunched.session == nil)
        #expect(relaunched.notice == .needsPermission)
    }

    @Test func grantingPermissionDuringSessionEnablesLidMode() {
        defaults.set(false, forKey: SleepController.lidClosedKey)
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        let endsAt = controller.session?.endsAt
        sleepSwitch.error = .commandFailed
        controller.setStaysAwakeWithLidClosed(true)
        #expect(controller.notice == .needsPermission)
        #expect(!controller.staysAwakeWithLidClosed)

        sleepSwitch.error = nil
        controller.permissionPromptFinished(granted: true)
        #expect(controller.staysAwakeWithLidClosed)
        #expect(sleepSwitch.isDisabled)
        #expect(controller.session?.endsAt == endsAt)
        #expect(controller.notice == .permissionGranted)
    }

    @Test func grantingPermissionDuringSessionDisablesLidMode() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        sleepSwitch.error = .commandFailed
        controller.setStaysAwakeWithLidClosed(false)
        #expect(controller.notice == .stillBlocked)

        sleepSwitch.error = nil
        controller.permissionPromptFinished(granted: true)
        #expect(!controller.staysAwakeWithLidClosed)
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.session != nil)
    }

    @Test func grantingPermissionRetriesOutsideRestore() {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        sleepSwitch.error = .commandFailed
        controller.restoreNormalSleep()
        #expect(controller.staysAwakeWithLidClosed)

        sleepSwitch.error = nil
        controller.permissionPromptFinished(granted: true)
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.notice == .permissionGranted)
    }

    @Test func grantingPermissionWhileOffDoesNotBlockSleep() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.launch()

        sleepSwitch.error = nil
        controller.permissionPromptFinished(granted: true)
        #expect(controller.isPermitted)
        #expect(controller.session == nil)
        #expect(!sleepSwitch.isDisabled)
        #expect(controller.notice == .permissionGranted)
    }
}
