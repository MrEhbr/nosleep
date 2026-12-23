import Foundation
import os

/// Starts and stops sessions when the app launches or the power source changes.
@MainActor
public final class Automation {
    private let controller: SleepController
    private let preferences: Preferences
    private let duration: () -> TimeInterval?
    private var wasOnBattery: Bool

    public init(
        controller: SleepController, preferences: Preferences,
        duration: @escaping () -> TimeInterval?
    ) {
        self.controller = controller
        self.preferences = preferences
        self.duration = duration
        wasOnBattery = controller.conditions().isOnBattery
    }

    public func launch(now: Date = .now) {
        if preferences.turnsOnAtLaunch { startIfOff(now: now) }
    }

    /// Does nothing until the power source differs from the last call.
    public func checkPower(now: Date = .now) {
        let isOnBattery = controller.conditions().isOnBattery
        guard isOnBattery != wasOnBattery else { return }
        wasOnBattery = isOnBattery
        Logger.noSleep.notice("Power: \(isOnBattery ? "battery" : "external", privacy: .public)")
        if isOnBattery {
            if preferences.turnsOffWhenUnplugged { controller.stop(notice: .turnedOff(.unplugged)) }
        } else if preferences.turnsOnWhenPluggedIn {
            startIfOff(now: now)
        }
    }

    private func startIfOff(now: Date) {
        guard controller.session == nil else { return }
        controller.start(duration: duration(), now: now)
    }
}
