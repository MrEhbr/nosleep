import Foundation
import Testing

@testable import NoSleepCore

extension SleepControllerTests {
    @Test(arguments: [
        (SleepSwitchError.commandFailed, Notice.needsPermission), (.notApplied, .settingIgnored),
    ])
    func failedLidModeStillStartsWithLidOpen(error: SleepSwitchError, notice: Notice) {
        sleepSwitch.disableError = error
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.session?.endsAt == now.addingTimeInterval(3600))
        #expect(idleBlocker.isHeld)
        #expect(!controller.isLidSleepBlocked)
        #expect(controller.notice == notice)

        controller.stop()
        #expect(controller.session == nil)
        #expect(!idleBlocker.isHeld)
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

    @Test func outsideRestoreTurnsLidModeOffButKeepsSession() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        sleepSwitch.isDisabled = false
        controller.tick(now: now)
        #expect(!controller.staysAwakeWithLidClosed)
        #expect(controller.notice == .lidModeEndedOutside)
        #expect(controller.session != nil)
        #expect(idleBlocker.isHeld)
        #expect(sleepSwitch.didCancelRestoreOnExit)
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

    @Test func missingLidModeIsVisibleUntilFixedOrDeclined() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        #expect(!controller.isMissingLidMode)
        controller.start(duration: nil, now: now)
        #expect(controller.isMissingLidMode)
        #expect(!controller.isLidModeOn)

        sleepSwitch.error = nil
        controller.setStaysAwakeWithLidClosed(true)
        #expect(!controller.isMissingLidMode)
        #expect(controller.isLidModeOn)

        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(controller.isMissingLidMode)
        controller.dismissNotice()
        #expect(!controller.isMissingLidMode)
    }

    @Test func outsideDisableStaysKnownAfterDismissal() {
        sleepSwitch.isDisabled = true
        let controller = makeController()
        controller.sync()
        controller.dismissNotice()
        controller.sync()
        #expect(controller.isSleepDisabledOutside)

        controller.restoreNormalSleep()
        #expect(!controller.isSleepDisabledOutside)
    }

    @Test func ownDisableIsNotReportedAsOutside() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        controller.sync()
        #expect(!controller.isSleepDisabledOutside)
    }

    @Test func outsideDisableReplacesOldStopMessage() {
        let controller = makeController()
        controller.start(duration: 60, now: now)
        controller.tick(now: now.addingTimeInterval(60))
        #expect(controller.notice == .turnedOff(.timerEnded))

        sleepSwitch.isDisabled = true
        controller.sync()
        #expect(controller.notice == .sleepDisabledOutside)
    }

    @Test func restoringOutsideChangeKeepsOwnSession() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        controller.restoreNormalSleep()
        #expect(sleepSwitch.isDisabled)
    }

    @Test func failedRestoreMessageClearsOnceSleepIsNormal() {
        let controller = makeController()
        sleepSwitch.isDisabled = true
        sleepSwitch.restoreError = .commandFailed
        controller.restoreNormalSleep()
        #expect(controller.notice == .stillBlocked)

        sleepSwitch.isDisabled = false
        controller.sync()
        #expect(controller.notice == nil)
    }
}
