import Foundation
import os

@MainActor
public protocol LidSleepBlocker: AnyObject {
    /// Called when macOS stops accepting the block. The hold has ended by then.
    var onLoss: (() -> Void)? { get set }
    func hold() throws
    /// While docked, takes effect after undocking.
    func release()
}

/// Keeps the lid switch on, and leaves a helper process to turn it off if this process exits.
public final class LidHold: LidSleepBlocker {
    public var onLoss: (() -> Void)?
    private let lidSwitch: any LidSwitch
    private let helperCommand: [String]
    private let renewalInterval: TimeInterval
    private let counter: HoldCounter
    private var watchdog: Watchdog?
    private var renewal: Timer?

    public convenience init() {
        self.init(
            lidSwitch: KernelLidSwitch(), helperCommand: LidSleepHelper.command,
            renewalInterval: 1, counter: HoldCounter())
    }

    /// Runs `helperCommand` with the hold's number as its last argument.
    init(
        lidSwitch: any LidSwitch, helperCommand: [String], renewalInterval: TimeInterval,
        counter: HoldCounter
    ) {
        self.lidSwitch = lidSwitch
        self.helperCommand = helperCommand
        self.renewalInterval = renewalInterval
        self.counter = counter
    }

    public func hold() throws {
        guard renewal == nil else { return }
        counter.advance()
        let watchdog = try makeWatchdog()
        do {
            try lidSwitch.setLidSleepBlocked(true)
        } catch {
            watchdog.disarm()
            throw error
        }
        self.watchdog = watchdog
        Logger.noSleep.notice("Lid sleep blocked")
        let timer = Timer(timeInterval: renewalInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.renew() }
        }
        RunLoop.main.add(timer, forMode: .common)
        renewal = timer
    }

    public func release() {
        renewal?.invalidate()
        renewal = nil
        let isDocked = lidSwitch.isDocked()
        if !isDocked, (try? lidSwitch.setLidSleepBlocked(false)) != nil {
            Logger.noSleep.notice("Lid sleep restored")
            watchdog?.disarm()
        } else {
            Logger.noSleep.notice("Lid sleep left to the helper, docked \(isDocked)")
            (watchdog ?? (try? makeWatchdog()))?.trigger()
        }
        watchdog = nil
    }

    private func renew() {
        do {
            try lidSwitch.setLidSleepBlocked(true)
        } catch {
            Logger.noSleep.error("Lid sleep block lost: \(error, privacy: .public)")
            release()
            onLoss?()
        }
    }

    private func makeWatchdog() throws -> Watchdog {
        try Watchdog(command: helperCommand + [String(counter.value)])
    }
}
