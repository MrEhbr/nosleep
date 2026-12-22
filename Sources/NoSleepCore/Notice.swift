public enum Notice: Equatable, Sendable {
    case notStarted(StopReason)
    case turnedOff(StopReason)
    case restoredAfterCrash
    case needsPermission
    case permissionGranted
    case permissionNotChanged
    case stillBlocked
    case settingIgnored
    case lidModeEndedOutside
    case sleepDisabledOutside

    public var message: String {
        switch self {
        case .notStarted(let reason): "Not started: \(reason.message)"
        case .turnedOff(let reason): "Turned off: \(reason.message)"
        case .restoredAfterCrash: "Restored normal sleep after an unexpected exit"
        case .needsPermission: "Lid-closed mode needs permission"
        case .permissionGranted: "Permission granted. You're ready to go"
        case .permissionNotChanged: "Permission wasn't changed"
        case .stillBlocked: "Couldn't restore normal sleep. Check the permission and try again"
        case .settingIgnored: "macOS ignored the sleep setting"
        case .lidModeEndedOutside:
            "Lid-closed mode was turned off outside NoSleep. The Mac will sleep when closed"
        case .sleepDisabledOutside:
            "Sleep is disabled outside NoSleep. The Mac won't sleep when closed"
        }
    }

    public var isError: Bool {
        switch self {
        case .needsPermission, .stillBlocked, .settingIgnored, .lidModeEndedOutside,
            .sleepDisabledOutside:
            true
        case .notStarted, .turnedOff, .restoredAfterCrash, .permissionGranted,
            .permissionNotChanged:
            false
        }
    }

    /// Whether installing the sudoers rule resolves the problem.
    public var isPermissionProblem: Bool {
        self == .needsPermission || self == .stillBlocked
    }
}
