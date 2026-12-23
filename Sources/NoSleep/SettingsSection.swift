import NoSleepCore
import SwiftUI

struct SettingsSection: View {
    let controller: SleepController
    let loginItem: LoginItem
    let permission: Permission
    let notifications: StopNotifications
    @Bindable var preferences: Preferences
    let removePermission: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            SettingRow(
                title: "Stay awake with lid closed", symbol: "laptopcomputer",
                isOn: controller.isLidModeOn,
                setOn: controller.setStaysAwakeWithLidClosed)
            SettingRow(
                title: "Keep screen on", symbol: "sun.max",
                isOn: controller.keepsScreenOn, setOn: controller.setKeepsScreenOn)
            SettingRow(
                title: "Launch at login", symbol: "power", detail: loginItem.notice,
                isOn: loginItem.isEnabled, setOn: loginItem.setEnabled)
            preferenceRow("Turn on at launch", "play", $preferences.turnsOnAtLaunch)
            preferenceRow("Turn on when plugged in", "bolt", $preferences.turnsOnWhenPluggedIn)
            preferenceRow(
                "Turn off when unplugged", "bolt.slash", $preferences.turnsOffWhenUnplugged)
            SettingRow(
                title: "Notify when it stops", symbol: "bell", detail: notifications.notice,
                isOn: preferences.notifiesWhenStopped, setOn: notifications.setEnabled)
            preferenceRow(
                "Click icon to turn on or off", "cursorarrow.click",
                $preferences.togglesWithClick,
                detail: preferences.togglesWithClick ? "Right-click opens this panel" : nil)
            preferenceRow("Colored menubar icon", "paintpalette", $preferences.colorsMenuBarIcon)

            Text("Always stops at \(StopReason.lowBatteryPercent)% battery or if your Mac gets hot")
                .font(.caption)
                .foregroundStyle(.glassSecondary)
                .padding(.top, 2)
            if permission.isInstalled {
                Button("Remove lid-closed permission…", action: removePermission)
                    .font(.caption)
                    .buttonStyle(RowButtonStyle())
                    .foregroundStyle(.glassSecondary)
                    .disabled(controller.session != nil || permission.isPrompting)
                    .help(
                        controller.session == nil
                            ? "Asks for an administrator password" : "Turn NoSleep off first")
            }
        }
    }

    private func preferenceRow(
        _ title: String, _ symbol: String, _ isOn: Binding<Bool>, detail: String? = nil
    ) -> some View {
        SettingRow(
            title: title, symbol: symbol, detail: detail, isOn: isOn.wrappedValue,
            setOn: { isOn.wrappedValue = $0 })
    }
}
