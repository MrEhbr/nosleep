import AppKit
import NoSleepCore
import SwiftUI

@main
struct NoSleepApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PanelView(
                controller: delegate.controller, loginItem: delegate.loginItem,
                permission: delegate.permission, updates: delegate.updates,
                releases: delegate.releases)
        } label: {
            MenuBarLabel(controller: delegate.controller)
        }
        .menuBarExtraStyle(.window)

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
    let loginItem = LoginItem()
    let permission = Permission()
    let releases: GitHubReleases
    let updates: UpdateChecker
    private var timer: Timer?
    private var activity: (any NSObjectProtocol)?

    override init() {
        let releases = GitHubReleases(repository: "MrEhbr/nosleep")
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
        self.releases = releases
        updates = UpdateChecker(
            currentVersion: version as? String ?? "0", latestTag: releases.latestTag)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.launch()
        Task { await updates.checkIfDue() }

        // Opts out of App Nap.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Monitoring battery, heat and session timer")
        let timer = Timer(timeInterval: 30, repeats: true) { [controller, updates] _ in
            MainActor.assumeIsolated {
                controller.tick()
                Task { await updates.checkIfDue() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }
}
