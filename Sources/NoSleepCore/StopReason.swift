import Foundation

public enum StopReason: Equatable, Sendable {
    case timerEnded
    case lowBattery
    case overheating
    case unplugged

    public static let lowBatteryPercent = 20

    public init?(endsAt: Date?, now: Date, conditions: SystemConditions) {
        if conditions.isOverheating {
            self = .overheating
        } else if let percent = conditions.dischargingBatteryPercent,
            percent <= Self.lowBatteryPercent
        {
            self = .lowBattery
        } else if let endsAt, now >= endsAt {
            self = .timerEnded
        } else {
            return nil
        }
    }

    public var message: String {
        switch self {
        case .timerEnded: "Timer ended"
        case .lowBattery: "Battery at \(Self.lowBatteryPercent)% or below"
        case .overheating: "Mac is too hot"
        case .unplugged: "Mac was unplugged"
        }
    }
}
