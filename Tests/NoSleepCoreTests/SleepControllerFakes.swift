import Foundation

@testable import NoSleepCore

@MainActor
final class FakeLidBlocker: LidSleepBlocker {
    var onLoss: (() -> Void)?
    var isHeld = false
    var fails = false
    var beforeHold: (() -> Void)?

    func hold() throws {
        beforeHold?()
        if fails { throw LidSwitchError.unavailable }
        isHeld = true
    }

    func release() { isHeld = false }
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
