import AppKit
import NoSleepCore
import SwiftUI

struct PanelView: View {
    let controller: SleepController
    let loginItem: LoginItem
    let permission: Permission
    let updates: UpdateChecker
    let releases: GitHubReleases
    @AppStorage("awakeDuration") private var duration = AwakeDuration.oneHour
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if let notice = controller.notice {
                noticeView(notice)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.animation(.easeOut(duration: 0.2)),
                            removal: .identity))
            }
            powerButton.geometryGroup()
            durations
            Divider()
            options
            Divider()
            CommandPreview(controller: controller, duration: duration)
            footer
        }
        .padding(18)
        .frame(width: 340)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) {
            _ in refresh()
        }
    }

    private func refresh() {
        controller.sync()
        permission.refresh()
        loginItem.refresh()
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

    private var header: some View {
        HStack {
            Text("nosleep")
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
            Spacer()
            timer
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(
                    isAwake
                        ? AnyShapeStyle(LitStyle(scheme).content)
                        : AnyShapeStyle(Color.glassSecondary)
                )
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(
                    isAwake ? AnyShapeStyle(LitStyle(scheme).fill) : AnyShapeStyle(.quaternary),
                    in: .capsule)
        }
    }

    @ViewBuilder private var timer: some View {
        if let endsAt = controller.session?.endsAt {
            Text(timerInterval: Date.now...max(.now, endsAt), countsDown: true)
        } else {
            Text(isAwake ? "on" : "off")
        }
    }

    private var powerButton: some View {
        Button {
            if isAwake {
                controller.stop()
            } else {
                controller.start(duration: duration.seconds.map(TimeInterval.init))
            }
        } label: {
            Label(
                isAwake ? "Awake. Click to stop" : "Click to stay awake",
                systemImage: isAwake ? "sun.max.fill" : "moon.zzz.fill"
            )
            .font(.system(size: 14, weight: .semibold))
            .contentTransition(.symbolEffect(.replace))
            .animation(.snappy(duration: 0.2), value: isAwake)
        }
        .buttonStyle(GlassTileStyle(isLit: isAwake, cornerRadius: 16))
        .frame(height: 60)
    }

    private var durations: some View {
        GlassEffectContainer(spacing: 2) {
            HStack(spacing: 5) {
                ForEach(AwakeDuration.allCases) { option in
                    Button {
                        duration = option
                        controller.changeDuration(to: option.seconds.map(TimeInterval.init))
                    } label: {
                        if let label = option.label {
                            Text(label)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        } else {
                            Image(systemName: "infinity")
                                .font(.system(size: 15, weight: .semibold))
                        }
                    }
                    .buttonStyle(GlassTileStyle(isLit: option == duration, cornerRadius: 9))
                    .accessibilityLabel(option.accessibilityLabel)
                    .accessibilityAddTraits(option == duration ? .isSelected : [])
                }
            }
            .frame(height: 32)
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 12) {
            OptionRow(
                title: "Stay awake with lid closed",
                detail: controller.staysAwakeWithLidClosed
                    ? "Restored when you quit" : "Sleeps when lid closes",
                symbol: "laptopcomputer",
                isOn: controller.staysAwakeWithLidClosed,
                setOn: controller.setStaysAwakeWithLidClosed)
            OptionRow(
                title: "Also keep screen on",
                detail: controller.keepsScreenOn ? "Screen stays on" : "Screen can turn off",
                symbol: "sun.max",
                isOn: controller.keepsScreenOn,
                setOn: controller.setKeepsScreenOn)
            OptionRow(
                title: "Launch at login",
                detail: loginItem.notice ?? "Starts switched off",
                symbol: "power",
                isOn: loginItem.isEnabled,
                setOn: loginItem.setEnabled)
        }
    }

    private var footer: some View {
        HStack {
            TimelineView(.periodic(from: .now, by: 10)) { _ in
                Text(batteryStatus)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.glassSecondary)
            }
            Spacer()
            Menu("More", systemImage: "ellipsis") {
                if permission.isInstalled {
                    Button("Remove Permission…", action: removePermission)
                        .disabled(isAwake)
                } else if controller.isPermitted {
                    Text("Permission set by system configuration")
                } else {
                    Button("Allow Lid-Closed Mode…", action: grantPermission)
                }
                Divider()
                if let version = updates.newVersion {
                    Button("Download Version \(version)…") { openURL(releases.latestPage) }
                }
                Button("About NoSleep") {
                    openWindow(id: AboutView.windowID)
                    NSApplication.shared.activate()
                }
            }
            .labelStyle(.iconOnly)
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .frame(width: 36)
            .overlay(alignment: .topTrailing) {
                if updates.newVersion != nil {
                    Circle()
                        .fill(.orange)
                        .frame(width: 7, height: 7)
                        .offset(x: 1, y: -1)
                        .allowsHitTesting(false)
                }
            }
            .disabled(permission.isPrompting)
            .help(updates.newVersion.map { "Version \($0) is available" } ?? "More options")
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Quit \(Text("⌘Q").foregroundStyle(.glassSecondary))")
                    .fontWeight(.semibold)
            }
            .keyboardShortcut("q")
            .frame(width: 80)
            .help("Quit and restore normal sleep")
        }
        .buttonStyle(GlassTileStyle(isLit: false, cornerRadius: 9))
        .frame(height: 30)
    }

    private var batteryStatus: String {
        guard let percent = controller.conditions().dischargingBatteryPercent else {
            return "on external power"
        }
        return "\(percent)%, stops at \(StopReason.lowBatteryPercent)%"
    }
}
