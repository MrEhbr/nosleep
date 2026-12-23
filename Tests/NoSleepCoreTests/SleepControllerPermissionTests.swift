import Foundation
import Testing

@testable import NoSleepCore

extension SleepControllerTests {
    @Test func grantingPermissionAfterStartCoversClosedLid() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        sleepSwitch.error = nil
        controller.permissionPromptFinished(granted: true)
        #expect(controller.isLidSleepBlocked)
        #expect(controller.session?.endsAt == now.addingTimeInterval(3600))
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

    @Test func permissionWarningReturnsAfterStop() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.launch()
        controller.start(duration: nil, now: now)
        controller.stop()
        #expect(controller.notice == .needsPermission)
    }

    @Test func permissionAddedOutsideClearsWarning() {
        sleepSwitch.error = .commandFailed
        let controller = makeController()
        controller.launch()
        controller.recheckMissingPermission()
        #expect(controller.notice == .needsPermission)

        sleepSwitch.error = nil
        controller.recheckMissingPermission()
        #expect(controller.notice == nil)
    }
}
