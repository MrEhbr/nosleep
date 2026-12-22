import Foundation
import IOKit.pwr_mgt

@MainActor
public protocol IdleSleepBlocker {
    /// Replaces any earlier hold.
    func hold(keepScreenOn: Bool)
    func release()
}

/// Equivalent of `caffeinate -i` and `caffeinate -di`. macOS releases it when the process exits.
public final class PowerAssertion: IdleSleepBlocker {
    private var id: IOPMAssertionID?

    public init() {}

    public func hold(keepScreenOn: Bool) {
        let previous = id
        let type =
            keepScreenOn
            ? kIOPMAssertPreventUserIdleDisplaySleep : kIOPMAssertPreventUserIdleSystemSleep
        var created = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "NoSleep session" as CFString, &created)
        guard result == kIOReturnSuccess else { return }
        id = created
        if let previous { IOPMAssertionRelease(previous) }
    }

    public func release() {
        if let id { IOPMAssertionRelease(id) }
        id = nil
    }
}
