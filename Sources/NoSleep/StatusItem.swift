import AppKit
import NoSleepCore
import Observation
import SwiftUI

/// The menubar icon and the panel it opens.
@MainActor
final class StatusItem: NSObject, NSPopoverDelegate {
    private struct Appearance: Equatable {
        let isAwake: Bool
        let isMissingLidMode: Bool
        let remaining: String?
        let isColored: Bool
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let controller: SleepController
    private let preferences: Preferences
    private var closedAt = Date.distantPast

    init(
        controller: SleepController, preferences: Preferences, panel: some View
    ) {
        self.controller = controller
        self.preferences = preferences
        super.init()

        let host = NSHostingController(rootView: panel)
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        observeAppearance()
    }

    /// Switches the session and opens the panel when there is something to report.
    private func toggleAwake() {
        controller.toggle()
        if controller.notice != nil { showPanel() }
    }

    private func showPanel() {
        guard let button = item.button, !popover.isShown else { return }
        NSApplication.shared.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        let window = popover.contentViewController?.view.window
        window?.makeKey()
        window?.makeFirstResponder(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        closedAt = .now
    }

    @objc private func screensChanged() {
        popover.close()
    }

    @objc private func clicked() {
        let event = NSApplication.shared.currentEvent
        let isSecondary =
            event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true
        if preferences.togglesWithClick, !isSecondary {
            toggleAwake()
        } else if popover.isShown {
            popover.performClose(nil)
        } else if closedAt.timeIntervalSinceNow < -0.3 {
            showPanel()
        }
    }

    private func observeAppearance() {
        let appearances = Observations { [controller, preferences] in
            Appearance(
                isAwake: controller.session != nil,
                isMissingLidMode: controller.isMissingLidMode,
                remaining: controller.session?.remainingLabel(at: controller.lastUpdate),
                isColored: preferences.colorsMenuBarIcon)
        }
        Task { [weak self] in
            for await appearance in appearances { self?.apply(appearance) }
        }
    }

    private func apply(_ appearance: Appearance) {
        let (name, label) =
            if !appearance.isAwake {
                ("moon.zzz", "NoSleep, off")
            } else if appearance.isMissingLidMode {
                (
                    "sun.max.trianglebadge.exclamationmark.fill",
                    "NoSleep, awake with the lid open only"
                )
            } else {
                ("sun.max.fill", "NoSleep, awake")
            }
        let symbol = NSImage(
            systemSymbolName: name,
            accessibilityDescription: label)
        if appearance.isAwake, appearance.isColored {
            let image = symbol?.withSymbolConfiguration(.init(paletteColors: [.systemOrange]))
            image?.isTemplate = false
            item.button?.image = image
        } else {
            item.button?.image = symbol
        }
        item.button?.setAccessibilityLabel(
            [label, appearance.remaining].compactMap(\.self).joined(separator: ", "))
    }
}
