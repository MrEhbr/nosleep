import Foundation
import Observation

@MainActor
@Observable
public final class SleepController {
    public private(set) var session: Session?
    public private(set) var notice: Notice?
    public private(set) var staysAwakeWithLidClosed: Bool
    public private(set) var keepsScreenOn: Bool
    /// Result of the latest attempt to use or check the permission.
    public private(set) var isPermitted = false
    /// Time of the last state change or `tick`.
    public private(set) var lastUpdate = Date.now

    static let needsRestoreKey = "needsSleepRestore"
    static let lidClosedKey = "staysAwakeWithLidClosed"
    static let screenOnKey = "keepsScreenOn"

    public let conditions: () -> SystemConditions
    private let sleepSwitch: any SleepSwitch
    private let idleBlocker: any IdleSleepBlocker
    private let defaults: UserDefaults
    private var isLidSleepBlocked = false
    private var isSwitching = false
    private var isStopPending = false
    private var ignoresOutsideDisable = false

    public init(
        sleepSwitch: any SleepSwitch = PmsetSleepSwitch(),
        idleBlocker: any IdleSleepBlocker = PowerAssertion(),
        defaults: UserDefaults = .standard,
        conditions: @escaping () -> SystemConditions = SystemConditions.current
    ) {
        self.sleepSwitch = sleepSwitch
        self.idleBlocker = idleBlocker
        self.defaults = defaults
        self.conditions = conditions
        staysAwakeWithLidClosed = Self.savedLidOption(in: defaults)
        keepsScreenOn = defaults.object(forKey: Self.screenOnKey) as? Bool ?? false
    }

    private static func savedLidOption(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: lidClosedKey) as? Bool ?? true
    }

    public func start(duration: TimeInterval?, now: Date = .now) {
        if let reason = StopReason(endsAt: nil, now: now, conditions: conditions()) {
            notice = .notStarted(reason)
            return
        }

        notice = nil
        if staysAwakeWithLidClosed {
            blockLidSleep()
            guard isLidSleepBlocked, notice == nil else {
                if isLidSleepBlocked {
                    session = Session(endsAt: nil)
                    isStopPending = true
                }
                return
            }
        }
        idleBlocker.hold(keepScreenOn: keepsScreenOn)
        session = Session(endsAt: duration.map(now.addingTimeInterval))
        lastUpdate = now
    }

    /// Restarts the running session's timer; `nil` removes it.
    public func changeDuration(to duration: TimeInterval?, now: Date = .now) {
        guard session != nil else { return }
        session = Session(endsAt: duration.map(now.addingTimeInterval))
        lastUpdate = now
    }

    public func setStaysAwakeWithLidClosed(_ enabled: Bool) {
        if session != nil {
            notice = nil
            if enabled { blockLidSleep() } else { unblockLidSleep() }
            guard isLidSleepBlocked == enabled else { return }
        }
        staysAwakeWithLidClosed = enabled
        defaults.set(enabled, forKey: Self.lidClosedKey)
        if isStopPending { stop() }
        checkPermission()
    }

    /// Warns while off when lid-closed mode is selected but not permitted.
    public func checkPermission() {
        guard session == nil else { return }
        isPermitted = sleepSwitch.hasPermission()
        if staysAwakeWithLidClosed, !isPermitted {
            notice = .needsPermission
        } else if notice == .needsPermission {
            notice = nil
        }
    }

    public func setKeepsScreenOn(_ enabled: Bool) {
        keepsScreenOn = enabled
        defaults.set(enabled, forKey: Self.screenOnKey)
        if session != nil { idleBlocker.hold(keepScreenOn: enabled) }
    }

    public func dismissNotice() {
        if notice == .sleepDisabledOutside { ignoresOutsideDisable = true }
        notice = nil
    }

    public func stop(notice: Notice? = nil) {
        guard session != nil else { return }
        unblockLidSleep()
        isStopPending = isLidSleepBlocked
        guard !isLidSleepBlocked else { return }
        endSession(notice: notice)
    }

    private func endSession(notice: Notice?) {
        idleBlocker.release()
        session = nil
        isStopPending = false
        staysAwakeWithLidClosed = Self.savedLidOption(in: defaults)
        self.notice = notice
    }

    /// Reconciles the state with a sleep setting changed by another program.
    public func sync() {
        guard !isSwitching, let isDisabled = sleepSwitch.isSleepDisabled() else { return }
        switch (isLidSleepBlocked, isDisabled) {
        case (true, false):
            sleepSwitch.relinquish()
            defaults.set(false, forKey: Self.needsRestoreKey)
            isLidSleepBlocked = false
            if isStopPending {
                endSession(notice: nil)
            } else {
                staysAwakeWithLidClosed = false
                notice = .lidModeEndedOutside
            }
        case (false, true):
            if notice == nil, !ignoresOutsideDisable { notice = .sleepDisabledOutside }
        case (false, false):
            ignoresOutsideDisable = false
            if notice == .sleepDisabledOutside || notice == .stillBlocked { notice = nil }
        case (true, true):
            break
        }
    }

    /// Reports the result of an administrator prompt and retries the change that needed it.
    public func permissionPromptFinished(granted: Bool) {
        guard granted else {
            if notice?.isPermissionProblem != true { notice = .permissionNotChanged }
            return
        }
        let problem = notice
        isPermitted = true
        notice = nil
        if isStopPending {
            stop()
        } else if session != nil, problem == .needsPermission {
            setStaysAwakeWithLidClosed(true)
        } else if session != nil, problem == .stillBlocked {
            setStaysAwakeWithLidClosed(false)
        } else if problem == .stillBlocked {
            restoreNormalSleep()
        }
        if notice == nil { notice = .permissionGranted }
    }

    /// Clears a sleep block set by another program.
    public func restoreNormalSleep() {
        guard !isLidSleepBlocked else { return }
        do {
            try setSleepDisabled(false)
            notice = nil
        } catch SleepSwitchError.notApplied {
            notice = .settingIgnored
        } catch {
            notice = .stillBlocked
        }
    }

    /// Ends the session when its timer, the battery, or heat requires it, and retries a failed stop.
    public func tick(now: Date = .now) {
        guard !isSwitching else { return }
        sync()
        guard let session else { return }
        lastUpdate = now
        if let reason = StopReason(endsAt: session.endsAt, now: now, conditions: conditions()) {
            stop(notice: .turnedOff(reason))
        } else if isStopPending {
            stop()
        }
    }

    /// Brings the state in line with the system when the app launches.
    public func launch() {
        restoreAfterCrash()
        sync()
        checkPermission()
    }

    /// Restores normal sleep when a previous run exited without doing so.
    func restoreAfterCrash() {
        guard defaults.bool(forKey: Self.needsRestoreKey) else { return }
        isLidSleepBlocked = true
        session = Session(endsAt: nil)
        stop(notice: .restoredAfterCrash)
    }

    private func setSleepDisabled(_ disabled: Bool) throws {
        isSwitching = true
        defer { isSwitching = false }
        do {
            try sleepSwitch.setSleepDisabled(disabled)
            isPermitted = true
        } catch {
            isPermitted = error as? SleepSwitchError == .notApplied
            throw error
        }
    }

    private func blockLidSleep() {
        guard !isLidSleepBlocked else { return }
        // Persisted before the switch changes.
        defaults.set(true, forKey: Self.needsRestoreKey)
        isLidSleepBlocked = true
        do {
            try setSleepDisabled(true)
        } catch SleepSwitchError.notApplied {
            unblockLidSleep()
            if !isLidSleepBlocked { notice = .settingIgnored }
        } catch {
            defaults.set(false, forKey: Self.needsRestoreKey)
            isLidSleepBlocked = false
            notice = .needsPermission
        }
    }

    private func unblockLidSleep() {
        guard isLidSleepBlocked else { return }
        do {
            try setSleepDisabled(false)
            defaults.set(false, forKey: Self.needsRestoreKey)
            isLidSleepBlocked = false
        } catch {
            notice = .stillBlocked
        }
    }
}
