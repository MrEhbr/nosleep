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
    /// Whether the running session also covers a closed lid.
    public private(set) var isLidSleepBlocked = false
    /// Whether another program disabled sleep, as of the last `sync`.
    public private(set) var isSleepDisabledOutside = false
    /// Whether a requested stop is waiting for normal sleep to be restored.
    public private(set) var isStopPending = false
    /// Time of the last state change or `tick`.
    public private(set) var lastUpdate = Date.now

    /// The lid option while off, and what is actually in effect while on.
    public var isLidModeOn: Bool {
        session == nil ? staysAwakeWithLidClosed : isLidSleepBlocked
    }

    /// Whether a session runs without the lid-closed mode the user asked for.
    public var isMissingLidMode: Bool {
        session != nil && !isLidSleepBlocked
            && (staysAwakeWithLidClosed || notice == .lidModeEndedOutside)
    }

    static let needsRestoreKey = "needsSleepRestore"
    static let lidClosedKey = "staysAwakeWithLidClosed"
    static let screenOnKey = "keepsScreenOn"

    public let conditions: () -> SystemConditions
    /// Called after a session ends for a reason other than the user turning it off.
    @ObservationIgnored public var onAutomaticStop: ((StopReason) -> Void)?
    /// Called once when such a stop could not restore normal sleep. `tick` keeps retrying.
    @ObservationIgnored public var onFailedStop: ((StopReason) -> Void)?
    private let sleepSwitch: any SleepSwitch
    private let idleBlocker: any IdleSleepBlocker
    private let defaults: UserDefaults
    private var stopNotice: Notice?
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

        let hasCrashNotice = notice == .restoredAfterCrash
        notice = nil
        if staysAwakeWithLidClosed {
            blockLidSleep()
            if isLidSleepBlocked, notice != nil {
                session = Session(endsAt: nil)
                isStopPending = true
                stopNotice = nil
                return
            }
        }
        if notice == nil, hasCrashNotice { notice = .restoredAfterCrash }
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

    /// Clears the permission warning if the permission was added outside NoSleep.
    public func recheckMissingPermission() {
        if notice == .needsPermission { checkPermission() }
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
        let isRetry = isStopPending
        if !isRetry { stopNotice = notice }
        unblockLidSleep()
        isStopPending = isLidSleepBlocked
        if !isStopPending {
            endSession()
        } else if !isRetry, case .turnedOff(let reason) = stopNotice {
            onFailedStop?(reason)
        }
    }

    private func endSession() {
        idleBlocker.release()
        session = nil
        isStopPending = false
        staysAwakeWithLidClosed = Self.savedLidOption(in: defaults)
        notice = stopNotice
        if notice == nil, staysAwakeWithLidClosed, !isPermitted { notice = .needsPermission }
        if case .turnedOff(let reason) = notice { onAutomaticStop?(reason) }
    }

    /// Reconciles the state with a sleep setting changed by another program.
    public func sync() {
        guard let isDisabled = sleepSwitch.isSleepDisabled() else { return }
        isSleepDisabledOutside = isDisabled && !isLidSleepBlocked
        switch (isLidSleepBlocked, isDisabled) {
        case (true, false):
            sleepSwitch.relinquish()
            defaults.set(false, forKey: Self.needsRestoreKey)
            isLidSleepBlocked = false
            if isStopPending {
                endSession()
            } else {
                staysAwakeWithLidClosed = false
                notice = .lidModeEndedOutside
            }
        case (false, true):
            if notice?.isError != true, !ignoresOutsideDisable { notice = .sleepDisabledOutside }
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
            if session == nil { notice = nil }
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
        sync()
        guard let session else { return }
        lastUpdate = now
        if isStopPending {
            stop()
        } else if let reason = StopReason(
            endsAt: session.endsAt, now: now, conditions: conditions())
        {
            stop(notice: .turnedOff(reason))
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
        do {
            try sleepSwitch.setSleepDisabled(disabled)
            isPermitted = true
            isSleepDisabledOutside = false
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
