import Foundation

enum AwakeDuration: Int, CaseIterable, Identifiable {
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120
    case fourHours = 240
    case eightHours = 480
    case untilTurnedOff = 0

    var id: Self { self }

    var seconds: Int? {
        self == .untilTurnedOff ? nil : rawValue * 60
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
        guard let seconds else { return "Until turned off" }
        return Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes], width: .wide))
    }
}
