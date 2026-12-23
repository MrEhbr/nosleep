import Foundation
import IOKit

@MainActor
public protocol SleepSwitch {
    func setSleepDisabled(_ disabled: Bool) throws
    /// Current system value, or `nil` when it cannot be read.
    func isSleepDisabled() -> Bool?
    /// Whether the setting can be changed. Leaves its value as it is.
    func hasPermission() -> Bool
    /// Gives up restoring sleep on exit, leaving the system value unchanged.
    func cancelRestoreOnExit()
}

public enum SleepSwitchError: Error {
    case commandFailed
    case notApplied
}

public final class PmsetSleepSwitch: SleepSwitch {
    private var watchdog: Watchdog?

    public init() {}

    public func setSleepDisabled(_ disabled: Bool) throws {
        if disabled, watchdog == nil {
            watchdog = try Watchdog(command: Self.command(disabled: false))
        }
        do {
            try Self.run(Self.command(disabled: disabled))
        } catch {
            if disabled { cancelRestoreOnExit() }
            throw error
        }
        try waitUntilApplied(disabled)
        if !disabled { cancelRestoreOnExit() }
    }

    public func hasPermission() -> Bool {
        (try? Self.run(Self.command(disabled: isSleepDisabled() ?? false))) != nil
    }

    public func cancelRestoreOnExit() {
        watchdog?.disarm()
        watchdog = nil
    }

    private static func command(disabled: Bool) -> [String] {
        ["/usr/bin/sudo", "-n", "/usr/bin/pmset", "-a", "disablesleep", disabled ? "1" : "0"]
    }

    static func run(_ command: [String]) throws {
        let process = Process()
        process.executableURL = URL(filePath: command[0])
        process.arguments = Array(command.dropFirst())
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let exited = process.makeExitSignal()
        try process.run()
        exited.wait()
        guard process.terminationStatus == 0 else { throw SleepSwitchError.commandFailed }
    }

    private func waitUntilApplied(_ disabled: Bool) throws {
        // powerd applies the setting asynchronously.
        for _ in 0..<20 {
            if isSleepDisabled() == disabled { return }
            Thread.sleep(forTimeInterval: 0.1)
        }
        throw SleepSwitchError.notApplied
    }

    public func isSleepDisabled() -> Bool? {
        let service = IOServiceGetMatchingService(
            kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(
            service, "SleepDisabled" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() as? Bool
    }
}
