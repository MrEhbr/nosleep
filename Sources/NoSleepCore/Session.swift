import Foundation

public struct Session: Equatable, Sendable {
    /// `nil` runs until turned off.
    public let endsAt: Date?

    public init(endsAt: Date?) {
        self.endsAt = endsAt
    }

    /// Time left rounded up to the minute, such as `7h 59m`, or `nil` without a timer.
    public func remainingLabel(at now: Date) -> String? {
        guard let endsAt else { return nil }
        let minutes = max(0, Int((endsAt.timeIntervalSince(now) / 60).rounded(.up)))
        let (hours, rest) = minutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}
