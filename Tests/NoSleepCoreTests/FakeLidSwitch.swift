@testable import NoSleepCore

@MainActor
final class FakeLidSwitch: LidSwitch {
    var isBlocked = false
    var docked = false
    var fails = false

    func setLidSleepBlocked(_ blocked: Bool) throws {
        if fails { throw LidSwitchError.unavailable }
        isBlocked = blocked
    }

    func isDocked() -> Bool { docked }
}
