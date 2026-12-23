import Foundation
import NoSleepCore

enum AwakeDuration: Int, CaseIterable, Identifiable {
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120
    case fourHours = 240
    case eightHours = 480
    case untilTurnedOff = 0

    static let storageKey = "awakeDuration"

    static var selected: Self {
        (UserDefaults.standard.object(forKey: storageKey) as? Int).flatMap(Self.init) ?? .oneHour
    }

    var id: Self { self }

    /// `nil` for the untimed option.
    var interval: TimeInterval? {
        self == .untilTurnedOff ? nil : TimeInterval(rawValue * 60)
    }

    /// `nil` for the untimed option.
    var label: String? {
        switch self {
        case .untilTurnedOff: nil
        case .fifteenMinutes, .thirtyMinutes: "\(rawValue)m"
        default: "\(rawValue / 60)h"
        }
    }

    var accessibilityLabel: String {
        guard let interval else { return "Until turned off" }
        return Duration.seconds(interval).formatted(
            .units(allowed: [.hours, .minutes], width: .wide))
    }
}

extension SleepController {
    /// Starts a session with the selected duration, or stops the running one.
    func toggle() {
        if session == nil {
            start(duration: AwakeDuration.selected.interval)
        } else {
            stop()
        }
    }
}
