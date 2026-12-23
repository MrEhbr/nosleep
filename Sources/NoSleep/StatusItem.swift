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
        let isStopPending: Bool
        let remaining: String?
        let isColored: Bool
    }

    private static let warningSymbol = "sun.max.trianglebadge.exclamationmark.fill"

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    /// Holds the panel in place while the icon changes width.
    private let anchor = NSWindow(
        contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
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

        anchor.backgroundColor = .clear
        anchor.isOpaque = false
        anchor.ignoresMouseEvents = true
        anchor.level = .statusBar
        anchor.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item.button?.imagePosition = .imageLeading
        observeAppearance()
    }

    /// Switches the session and opens the panel when there is something to report.
    private func toggleAwake() {
        controller.toggle()
        if controller.notice != nil { showPanel() }
    }

    private func showPanel() {
        guard let button = item.button, let menuBar = button.window, let view = anchor.contentView,
            !popover.isShown
        else { return }
        NSApplication.shared.activate()
        anchor.setFrame(
            menuBar.convertToScreen(button.convert(button.bounds, to: nil)), display: false)
        anchor.orderFront(nil)
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        let window = popover.contentViewController?.view.window
        window?.makeKey()
        window?.makeFirstResponder(nil)
    }

    private func closePanel() {
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        closedAt = .now
        anchor.orderOut(nil)
    }

    @objc private func clicked() {
        let event = NSApplication.shared.currentEvent
        let isSecondary =
            event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true
        if preferences.togglesWithClick, !isSecondary {
            toggleAwake()
        } else if popover.isShown {
            closePanel()
        } else if closedAt.timeIntervalSinceNow < -0.3 {
            showPanel()
        }
    }

    private func observeAppearance() {
        let appearances = Observations { [controller, preferences] in
            Appearance(
                isAwake: controller.session != nil,
                isMissingLidMode: controller.isMissingLidMode,
                isStopPending: controller.isStopPending,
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
            } else if appearance.isStopPending {
                (Self.warningSymbol, "NoSleep, couldn't turn off")
            } else if appearance.isMissingLidMode {
                (Self.warningSymbol, "NoSleep, awake with the lid open only")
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
        item.button?.title = appearance.remaining ?? ""
        item.button?.setAccessibilityLabel(
            [label, appearance.remaining].compactMap(\.self).joined(separator: ", "))
    }
}
