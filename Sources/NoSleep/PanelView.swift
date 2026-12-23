import AppKit
import NoSleepCore
import SwiftUI

struct PanelView: View {
    let controller: SleepController
    let loginItem: LoginItem
    let permission: Permission
    let preferences: Preferences
    let notifications: StopNotifications
    let updates: UpdateChecker
    @State private var showsSettings = false
    @AppStorage(AwakeDuration.storageKey) private var duration = AwakeDuration.oneHour
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            mainSwitch
            if let notice = controller.notice {
                noticeView(notice)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.animation(.easeOut(duration: 0.2)),
                            removal: .identity))
            }
            Divider()
            durations
            Divider()
            settings
            Divider()
            footer
        }
        .font(.system(size: 13))
        .padding(16)
        .frame(width: 300)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) {
            _ in refresh()
        }
    }

    private func refresh() {
        controller.sync()
        controller.recheckMissingPermission()
        permission.refresh()
        loginItem.refresh()
        notifications.refresh()
    }

    private func grantPermission() {
        permission.install(completion: controller.permissionPromptFinished)
    }

    private func removePermission() {
        permission.remove { removed in
            if removed {
                controller.checkPermission()
            } else {
                controller.permissionPromptFinished(granted: false)
            }
        }
    }

    @ViewBuilder private func noticeView(_ notice: Notice) -> some View {
        if notice == .needsPermission {
            PermissionCard(
                title: notice.message,
                decline: { controller.setStaysAwakeWithLidClosed(false) },
                grant: grantPermission)
        } else {
            NoticeBanner(
                notice: notice, dismiss: controller.dismissNotice,
                restoreSleep: controller.restoreNormalSleep,
                grantPermission: grantPermission)
        }
    }

    private var isAwake: Bool { controller.session != nil }

    private var mainSwitch: some View {
        Toggle(isOn: Binding(get: { isAwake }, set: { _ in controller.toggle() })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isAwake ? "Staying awake" : "NoSleep")
                    .font(.system(size: 15, weight: .semibold))
                Text(status)
                    .font(.system(size: 11))
                    .foregroundStyle(.glassSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .toggleStyle(LitSwitchStyle())
        .geometryGroup()
    }

    private var status: String {
        guard let session = controller.session else {
            return controller.isSleepDisabledOutside
                ? "Sleep is disabled outside NoSleep" : "Your Mac sleeps as usual"
        }
        let end = session.endsAt?.formatted(date: .omitted, time: .shortened) ?? "turned off"
        let lid =
            controller.isLidSleepBlocked ? "even with the lid closed" : "only with the lid open"
        return "Until \(end), \(lid)"
    }

    private var durations: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Duration")
            HStack(spacing: 5) {
                ForEach(AwakeDuration.allCases) { option in
                    Button {
                        duration = option
                        controller.changeDuration(to: option.interval)
                    } label: {
                        if let label = option.label {
                            Text(label)
                                .font(.system(size: 11.5, weight: .semibold))
                        } else {
                            Image(systemName: "infinity")
                                .font(.system(size: 14, weight: .semibold))
                        }
                    }
                    .buttonStyle(CircleButtonStyle(isLit: option == duration, diameter: 34))
                    .accessibilityLabel(option.accessibilityLabel)
                    .accessibilityAddTraits(option == duration ? .isSelected : [])
                }
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                showsSettings.toggle()
            } label: {
                HStack {
                    sectionTitle("Settings")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.glassSecondary)
                        .rotationEffect(.degrees(showsSettings ? 90 : 0))
                }
            }
            .buttonStyle(RowButtonStyle())
            .accessibilityValue(showsSettings ? "Expanded" : "Collapsed")
            if showsSettings {
                SettingsSection(
                    controller: controller, loginItem: loginItem, permission: permission,
                    notifications: notifications, preferences: preferences,
                    removePermission: removePermission)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.glassSecondary)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                openWindow(id: AboutView.windowID)
                NSApplication.shared.activate()
            } label: {
                HStack(spacing: 6) {
                    Text("About NoSleep")
                    Spacer()
                    if let version = updates.newVersion {
                        Circle()
                            .fill(.lit)
                            .frame(width: 7, height: 7)
                        Text("\(version) available")
                            .font(.caption)
                            .foregroundStyle(.glassSecondary)
                    }
                }
            }
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack {
                    Text("Quit")
                    Spacer()
                    Text("⌘Q")
                        .foregroundStyle(.glassSecondary)
                }
            }
            .keyboardShortcut("q")
            .help("Quit and restore normal sleep")
        }
        .buttonStyle(RowButtonStyle())
    }
}
