import Foundation

@testable import NoSleepCore

@MainActor
final class FakeSwitch: SleepSwitch {
    var isDisabled = false
    var error: SleepSwitchError?
    var disableError: SleepSwitchError?
    var restoreError: SleepSwitchError?
    var didCancelRestoreOnExit = false
    var beforeSwitch: (() -> Void)?

    func setSleepDisabled(_ disabled: Bool) throws {
        beforeSwitch?()
        if let error { throw error }
        if !disabled, let restoreError { throw restoreError }
        if disabled, let disableError { throw disableError }
        isDisabled = disabled
    }

    func isSleepDisabled() -> Bool? { isDisabled }
    func hasPermission() -> Bool { error != .commandFailed }
    func cancelRestoreOnExit() { didCancelRestoreOnExit = true }
}

@MainActor
final class FakeIdleBlocker: IdleSleepBlocker {
    var isHeld = false
    var keepsScreenOn = false

    func hold(keepScreenOn: Bool) {
        isHeld = true
        keepsScreenOn = keepScreenOn
    }

    func release() { isHeld = false }
}
