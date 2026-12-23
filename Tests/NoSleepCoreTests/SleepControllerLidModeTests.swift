import Foundation
import Testing

@testable import NoSleepCore

extension SleepControllerTests {
    @Test func failedLidModeStillStartsWithLidOpen() {
        lidBlocker.fails = true
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        #expect(controller.session?.endsAt == now.addingTimeInterval(3600))
        #expect(idleBlocker.isHeld)
        #expect(!controller.isLidSleepBlocked)
        #expect(controller.notice == .lidModeUnavailable)

        controller.stop()
        #expect(controller.session == nil)
        #expect(!idleBlocker.isHeld)
        #expect(controller.notice == nil)
    }

    @Test func lidOptionOffNeverBlocksLidSleep() {
        let controller = makeController()
        controller.setStaysAwakeWithLidClosed(false)
        controller.start(duration: nil, now: now)
        #expect(controller.session != nil)
        #expect(idleBlocker.isHeld)
        #expect(!lidBlocker.isHeld)
        #expect(!controller.isMissingLidMode)
    }

    @Test func lidOptionAppliesDuringSession() {
        let controller = makeController()
        controller.start(duration: 3600, now: now)
        controller.setStaysAwakeWithLidClosed(false)
        #expect(!lidBlocker.isHeld)
        #expect(controller.session != nil)

        controller.setStaysAwakeWithLidClosed(true)
        #expect(lidBlocker.isHeld)
    }

    @Test func lidOptionChangedDuringSessionIsKeptAfterwards() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        controller.setStaysAwakeWithLidClosed(false)
        controller.stop()
        #expect(!controller.staysAwakeWithLidClosed)
    }

    @Test func missingLidModeIsVisibleUntilFixedOrDeclined() {
        lidBlocker.fails = true
        let controller = makeController()
        #expect(!controller.isMissingLidMode)
        controller.start(duration: nil, now: now)
        #expect(controller.isMissingLidMode)
        #expect(!controller.isLidModeOn)

        controller.setStaysAwakeWithLidClosed(false)
        #expect(!controller.isMissingLidMode)
        #expect(controller.notice == nil)

        controller.setStaysAwakeWithLidClosed(true)
        #expect(controller.isMissingLidMode)
        #expect(controller.notice == .lidModeUnavailable)

        lidBlocker.fails = false
        controller.setStaysAwakeWithLidClosed(true)
        #expect(!controller.isMissingLidMode)
        #expect(controller.isLidModeOn)
        #expect(controller.notice == nil)
    }

    @Test func lostLidModeIsReportedAndKeepsSession() {
        let controller = makeController()
        controller.start(duration: nil, now: now)
        lidBlocker.onLoss?()
        #expect(controller.session != nil)
        #expect(controller.isMissingLidMode)
        #expect(controller.notice == .lidModeUnavailable)
    }

    @Test func outsideDisableIsKnownAfterRefresh() {
        var isDisabled = true
        let controller = SleepController(
            lidBlocker: lidBlocker, idleBlocker: idleBlocker, defaults: defaults
        ) {
            SystemConditions(
                dischargingBatteryPercent: nil, isOverheating: false, isSleepDisabled: isDisabled)
        }
        #expect(!controller.isSleepDisabledOutside)
        controller.refresh()
        #expect(controller.isSleepDisabledOutside)

        isDisabled = false
        controller.tick(now: now)
        #expect(!controller.isSleepDisabledOutside)
    }
}
