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

    var seconds: Int? {
        self == .untilTurnedOff ? nil : rawValue * 60
    }

    var interval: TimeInterval? { seconds.map(TimeInterval.init) }

    /// `nil` for the untimed option.
    var label: String? {
        switch self {
        case .untilTurnedOff: nil
        case .fifteenMinutes, .thirtyMinutes: "\(rawValue)m"
        default: "\(rawValue / 60)h"
        }
    }

    var accessibilityLabel: String {
        guard let seconds else { return "Until turned off" }
        return Duration.seconds(seconds).formatted(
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
