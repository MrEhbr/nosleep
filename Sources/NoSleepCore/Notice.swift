public enum Notice: Equatable, Sendable {
    case notStarted(StopReason)
    case turnedOff(StopReason)
    case quitUnexpectedly
    case lidModeUnavailable

    public var message: String {
        switch self {
        case .notStarted(let reason): "Not started: \(reason.message)"
        case .turnedOff(let reason): "Turned off: \(reason.message)"
        case .quitUnexpectedly: "NoSleep quit unexpectedly last time"
        case .lidModeUnavailable:
            "macOS didn't allow lid-closed mode. The Mac will sleep when closed"
        }
    }

    public var isError: Bool { self == .lidModeUnavailable }
}
