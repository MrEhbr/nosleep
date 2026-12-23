import Foundation
import os

/// Entry point of the process that unblocks lid sleep after NoSleep exits.
@MainActor
public enum LidSleepHelper {
    private static let argument = "--restore-lid-sleep"
    /// Checks in a row that must find the Mac undocked after it was docked.
    static let checksAfterUndocking = 5

    public static var isRequested: Bool { CommandLine.arguments.contains(argument) }

    static var command: [String] {
        [Bundle.main.executablePath ?? CommandLine.arguments[0], argument]
    }

    public static func run() {
        let survived = [SIGTERM, SIGINT, SIGHUP]
        for number in survived { signal(number, SIG_IGN) }
        let hold = CommandLine.arguments.last.flatMap(UInt64.init) ?? 0
        run(
            for: hold, input: .standardInput, lidSwitch: KernelLidSwitch(), counter: HoldCounter()
        ) {
            for number in survived { signal(number, SIG_DFL) }
            RunLoop.main.run(until: .now + 2)
        }
    }

    /// Waits for `input` to end, then unblocks lid sleep unless a newer hold has started.
    static func run(
        for hold: UInt64, input: FileHandle, lidSwitch: some LidSwitch, counter: HoldCounter,
        pause: () -> Void
    ) {
        guard input.availableData.isEmpty else { return }
        Logger.noSleep.notice("Helper: started restoring, docked \(lidSwitch.isDocked())")
        var remainingChecks = 0
        while !counter.hasPassed(hold) {
            if lidSwitch.isDocked() {
                remainingChecks = checksAfterUndocking
            } else {
                remainingChecks = max(0, remainingChecks - 1)
                if remainingChecks == 0, (try? lidSwitch.setLidSleepBlocked(false)) != nil {
                    Logger.noSleep.notice("Helper: lid sleep restored")
                    return
                }
            }
            pause()
        }
        Logger.noSleep.notice("Helper: ended, a newer session is running")
    }
}
