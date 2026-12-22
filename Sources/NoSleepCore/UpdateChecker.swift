import Foundation
import Observation

@MainActor
@Observable
public final class UpdateChecker {
    public enum Status: Equatable, Sendable {
        case unknown
        case checking
        case upToDate
        case available(String)
        case failed
    }

    public let currentVersion: String
    public private(set) var status = Status.unknown
    public private(set) var checksAutomatically: Bool

    static let automaticKey = "checksForUpdates"

    private let defaults: UserDefaults
    private let latestTag: @Sendable () async throws -> String?
    private var nextCheck = Date.distantPast

    public init(
        currentVersion: String,
        defaults: UserDefaults = .standard,
        latestTag: @escaping @Sendable () async throws -> String?
    ) {
        self.currentVersion = currentVersion
        self.defaults = defaults
        self.latestTag = latestTag
        checksAutomatically = defaults.object(forKey: Self.automaticKey) as? Bool ?? true
    }

    public var newVersion: String? {
        if case .available(let version) = status { version } else { nil }
    }

    public func setChecksAutomatically(_ enabled: Bool) {
        checksAutomatically = enabled
        defaults.set(enabled, forKey: Self.automaticKey)
    }

    public func check(now: Date = .now) async {
        guard status != .checking else { return }
        status = .checking
        do {
            let latest = try await latestTag().map { $0.trimmingPrefix("v") }.map(String.init)
            if let latest, latest.compare(currentVersion, options: .numeric) == .orderedDescending {
                status = .available(latest)
            } else {
                status = .upToDate
            }
            nextCheck = now.addingTimeInterval(24 * 3600)
        } catch {
            status = .failed
            nextCheck = now.addingTimeInterval(3600)
        }
    }

    /// Checks once a day, or an hour after a failure. A failure keeps the previous status.
    public func checkIfDue(now: Date = .now) async {
        guard checksAutomatically, now >= nextCheck, status != .checking else { return }
        let previous = status
        await check(now: now)
        if status == .failed { status = previous }
    }
}
