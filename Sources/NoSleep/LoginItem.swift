import Observation
import ServiceManagement

@MainActor
@Observable
final class LoginItem {
    private(set) var isEnabled = SMAppService.mainApp.status == .enabled
    private(set) var notice: String?

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            notice = nil
        } catch {
            notice = "Couldn't change launch at login"
        }
        refresh()
        if SMAppService.mainApp.status == .requiresApproval {
            notice = "Allow NoSleep in System Settings > Login Items"
        }
    }

    func refresh() {
        let enabled = SMAppService.mainApp.status == .enabled
        if enabled != isEnabled { notice = nil }
        isEnabled = enabled
    }
}
