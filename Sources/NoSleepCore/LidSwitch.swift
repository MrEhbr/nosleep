import CoreGraphics
import Foundation
import IOKit.pwr_mgt

/// The kernel setting that makes a closed lid put the Mac to sleep.
@MainActor
public protocol LidSwitch {
    /// The setting outlives the process and is reset by a restart.
    func setLidSleepBlocked(_ blocked: Bool) throws
    /// Whether a Mac with a lid has external power and a display. macOS then blocks lid sleep
    /// itself, through the same setting, and unblocks it after undocking.
    func isDocked() -> Bool
}

public enum LidSwitchError: Error {
    case unavailable
}

/// `powerd` writes the same setting after waking and when the power source or a display changes.
public struct KernelLidSwitch: LidSwitch {
    public init() {}

    public func setLidSleepBlocked(_ blocked: Bool) throws {
        let service = PowerManagement.rootDomain
        guard service != IO_OBJECT_NULL else { throw LidSwitchError.unavailable }
        defer { IOObjectRelease(service) }
        var connection = io_connect_t(IO_OBJECT_NULL)
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == kIOReturnSuccess else {
            throw LidSwitchError.unavailable
        }
        defer { IOServiceClose(connection) }
        var input: UInt64 = blocked ? 1 : 0
        let result = IOConnectCallScalarMethod(
            connection, UInt32(kPMSetClamshellSleepState), &input, 1, nil, nil)
        guard result == kIOReturnSuccess else { throw LidSwitchError.unavailable }
    }

    public func isDocked() -> Bool {
        PowerManagement.flag("AppleClamshellState") != nil
            && !SystemConditions.current().isOnBattery && hasExternalDisplay
    }

    private var hasExternalDisplay: Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &displays, &count) == .success else { return false }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }
}
