import AppKit
import NoSleepCore
import SwiftUI
import os

@main
enum Main {
    static func main() {
        if LidSleepHelper.isRequested {
            LidSleepHelper.run()
        } else {
            NoSleepApp.main()
        }
    }
}

struct NoSleepApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("About NoSleep", id: AboutView.windowID) {
            AboutView(updates: delegate.updates, releases: delegate.releases)
                .windowMinimizeBehavior(.disabled)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = SleepController()
    let preferences = Preferences()
    let releases: GitHubReleases
    let updates: UpdateChecker
    private let notifications: StopNotifications
    private let automation: Automation
    private var statusItem: StatusItem?
    private var powerMonitor: PowerSourceMonitor?
    private var timer: Timer?
    private var activity: (any NSObjectProtocol)?

    override init() {
        let releases = GitHubReleases(repository: "MrEhbr/nosleep")
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
        self.releases = releases
        updates = UpdateChecker(
            currentVersion: version as? String ?? "0", latestTag: releases.latestTag)
        notifications = StopNotifications(preferences: preferences)
        automation = Automation(
            controller: controller, preferences: preferences,
            duration: { AwakeDuration.selected.interval })
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.noSleep.notice("NoSleep \(self.updates.currentVersion, privacy: .public) opened")
        controller.onAutomaticStop = notifications.sendStopped
        controller.launch()
        automation.launch()
        showStatusItem()
        let powerMonitor = PowerSourceMonitor { [automation] in automation.checkPower() }
        powerMonitor.start()
        self.powerMonitor = powerMonitor
        Task { await updates.checkIfDue() }

        // Opts out of App Nap.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Monitoring battery, heat and session timer")
        let timer = Timer(timeInterval: 30, repeats: true) { [controller, automation, updates] _ in
            MainActor.assumeIsolated {
                automation.checkPower()
                controller.tick()
                Task { await updates.checkIfDue() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func showStatusItem() {
        let panel = PanelView(
            controller: controller, loginItem: LoginItem(), preferences: preferences,
            notifications: notifications, updates: updates)
        statusItem = StatusItem(controller: controller, preferences: preferences, panel: panel)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
        Logger.noSleep.notice("NoSleep quit")
    }
}
