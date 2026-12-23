import Foundation
import Observation
import os

@MainActor
@Observable
public final class SleepController {
    public private(set) var session: Session?
    public private(set) var notice: Notice?
    public private(set) var staysAwakeWithLidClosed: Bool
    public private(set) var keepsScreenOn: Bool
    /// Whether the running session also covers a closed lid.
    public private(set) var isLidSleepBlocked = false {
        didSet { defaults.set(isLidSleepBlocked, forKey: Self.needsRestoreKey) }
    }
    /// Whether `pmset disablesleep` was on at the last `refresh`.
    public private(set) var isSleepDisabledOutside = false
    /// Time of the last state change or `tick`.
    public private(set) var lastUpdate = Date.now

    /// The lid option while off, and what is actually in effect while on.
    public var isLidModeOn: Bool {
        session == nil ? staysAwakeWithLidClosed : isLidSleepBlocked
    }

    /// Whether a session runs without the lid-closed mode the user asked for.
    public var isMissingLidMode: Bool {
        session != nil && !isLidSleepBlocked && staysAwakeWithLidClosed
    }

    static let needsRestoreKey = "needsSleepRestore"
    static let lidClosedKey = "staysAwakeWithLidClosed"
    static let screenOnKey = "keepsScreenOn"

    public let conditions: () -> SystemConditions
    /// Called after a session ends for a reason other than the user turning it off.
    @ObservationIgnored public var onAutomaticStop: ((StopReason) -> Void)?
    private let lidBlocker: any LidSleepBlocker
    private let idleBlocker: any IdleSleepBlocker
    private let defaults: UserDefaults

    public init(
        lidBlocker: any LidSleepBlocker = LidHold(),
        idleBlocker: any IdleSleepBlocker = PowerAssertion(),
        defaults: UserDefaults = .standard,
        conditions: @escaping () -> SystemConditions = SystemConditions.current
    ) {
        self.lidBlocker = lidBlocker
        self.idleBlocker = idleBlocker
        self.defaults = defaults
        self.conditions = conditions
        staysAwakeWithLidClosed = defaults.object(forKey: Self.lidClosedKey) as? Bool ?? true
        keepsScreenOn = defaults.object(forKey: Self.screenOnKey) as? Bool ?? false
        lidBlocker.onLoss = { [weak self] in
            self?.isLidSleepBlocked = false
            self?.notice = .lidModeUnavailable
        }
    }

    public func start(duration: TimeInterval?, now: Date = .now) {
        if let reason = StopReason(endsAt: nil, now: now, conditions: conditions()) {
            notice = .notStarted(reason)
            Logger.noSleep.notice("Not started: \(reason.message, privacy: .public)")
            return
        }

        if notice != .quitUnexpectedly { notice = nil }
        if staysAwakeWithLidClosed { blockLidSleep() }
        idleBlocker.hold(keepScreenOn: keepsScreenOn)
        session = Session(endsAt: duration.map(now.addingTimeInterval))
        lastUpdate = now
        logSession("On")
    }

    /// Restarts the running session's timer; `nil` removes it.
    public func changeDuration(to duration: TimeInterval?, now: Date = .now) {
        guard session != nil else { return }
        session = Session(endsAt: duration.map(now.addingTimeInterval))
        lastUpdate = now
        logSession("Timer changed")
    }

    public func setStaysAwakeWithLidClosed(_ enabled: Bool) {
        if session != nil {
            notice = nil
            if enabled { blockLidSleep() } else { unblockLidSleep() }
        }
        staysAwakeWithLidClosed = enabled
        defaults.set(enabled, forKey: Self.lidClosedKey)
    }

    public func setKeepsScreenOn(_ enabled: Bool) {
        keepsScreenOn = enabled
        defaults.set(enabled, forKey: Self.screenOnKey)
        if session != nil { idleBlocker.hold(keepScreenOn: enabled) }
    }

    public func dismissNotice() {
        notice = nil
    }

    public func stop(notice: Notice? = nil) {
        guard session != nil else { return }
        unblockLidSleep()
        idleBlocker.release()
        session = nil
        self.notice = notice
        Logger.noSleep.notice("\(notice?.message ?? "Turned off", privacy: .public)")
        if case .turnedOff(let reason) = notice { onAutomaticStop?(reason) }
    }

    /// Reads the system state that other programs can change.
    public func refresh() {
        isSleepDisabledOutside = conditions().isSleepDisabled
    }

    /// Ends the session when its timer, the battery, or heat requires it.
    public func tick(now: Date = .now) {
        refresh()
        guard let session else { return }
        lastUpdate = now
        if let reason = StopReason(endsAt: session.endsAt, now: now, conditions: conditions()) {
            stop(notice: .turnedOff(reason))
        }
    }

    /// Restores normal sleep when a previous run exited without doing so.
    public func launch() {
        refresh()
        guard defaults.bool(forKey: Self.needsRestoreKey) else { return }
        Logger.noSleep.notice("The last run ended without restoring lid sleep")
        isLidSleepBlocked = true
        unblockLidSleep()
        notice = .quitUnexpectedly
    }

    private func logSession(_ event: String) {
        let timeLeft = session?.remainingLabel(at: lastUpdate) ?? "no timer"
        Logger.noSleep.notice(
            """
            \(event, privacy: .public): \(timeLeft, privacy: .public), \
            lid mode \(self.isLidSleepBlocked), screen on \(self.keepsScreenOn)
            """)
    }

    private func blockLidSleep() {
        guard !isLidSleepBlocked else { return }
        // Saves the restore flag before the switch changes.
        isLidSleepBlocked = true
        do {
            try lidBlocker.hold()
        } catch {
            isLidSleepBlocked = false
            notice = .lidModeUnavailable
            Logger.noSleep.error("Lid sleep not blocked: \(error, privacy: .public)")
        }
    }

    private func unblockLidSleep() {
        guard isLidSleepBlocked else { return }
        lidBlocker.release()
        isLidSleepBlocked = false
    }
}
