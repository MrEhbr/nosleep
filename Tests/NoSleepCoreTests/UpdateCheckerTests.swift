import Foundation
import Testing

@testable import NoSleepCore

private actor FakeReleases {
    var tag: String?
    var isOffline = false
    private(set) var requests = 0

    init(tag: String?) { self.tag = tag }

    func setOffline(_ offline: Bool) { isOffline = offline }

    func latest() throws -> String? {
        requests += 1
        if isOffline { throw URLError(.notConnectedToInternet) }
        return tag
    }
}

/// Starts a second check while the first one is waiting for its answer.
@MainActor
private final class NestedCheck {
    weak var checker: UpdateChecker?
    private(set) var requests = 0
    private let isAutomatic: Bool
    private let now: Date

    init(isAutomatic: Bool, now: Date) {
        self.isAutomatic = isAutomatic
        self.now = now
    }

    func request() async {
        requests += 1
        guard requests == 1 else { return }
        if isAutomatic {
            await checker?.checkIfDue(now: now)
        } else {
            await checker?.check(now: now)
        }
    }
}

@MainActor
struct UpdateCheckerTests {
    private let defaults = InMemoryDefaults()
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func makeChecker(_ releases: FakeReleases, current: String = "0.9.0") -> UpdateChecker {
        UpdateChecker(currentVersion: current, defaults: defaults) { try await releases.latest() }
    }

    @Test(
        arguments: [
            ("v0.10.0", .available("0.10.0")), ("v1.0.0", .available("1.0.0")),
            ("v0.9.0", .upToDate), ("v0.8.9", .upToDate), (nil, .upToDate),
        ] as [(String?, UpdateChecker.Status)])
    func comparesVersionsByNumber(tag: String?, status: UpdateChecker.Status) async {
        let checker = makeChecker(FakeReleases(tag: tag))
        await checker.check(now: now)
        #expect(checker.status == status)
    }

    @Test func automaticCheckRunsOnceADay() async {
        let releases = FakeReleases(tag: "v0.9.0")
        let checker = makeChecker(releases)
        await checker.checkIfDue(now: now)
        await checker.checkIfDue(now: now.addingTimeInterval(23 * 3600))
        #expect(await releases.requests == 1)

        await checker.checkIfDue(now: now.addingTimeInterval(24 * 3600))
        #expect(await releases.requests == 2)
    }

    @Test func automaticFailureKeepsStatusAndRetriesInAnHour() async {
        let releases = FakeReleases(tag: "v1.0.0")
        let checker = makeChecker(releases)
        await checker.checkIfDue(now: now)
        await releases.setOffline(true)

        let nextDay = now.addingTimeInterval(24 * 3600)
        await checker.checkIfDue(now: nextDay)
        #expect(checker.newVersion == "1.0.0")
        await checker.checkIfDue(now: nextDay.addingTimeInterval(1800))
        #expect(await releases.requests == 2)
        await checker.checkIfDue(now: nextDay.addingTimeInterval(3600))
        #expect(await releases.requests == 3)
    }

    @Test(arguments: [true, false])
    func runningCheckIsNotRepeated(automatic: Bool) async {
        let nested = NestedCheck(isAutomatic: automatic, now: now)
        let checker = UpdateChecker(currentVersion: "0.9.0", defaults: defaults) {
            await nested.request()
            return nil
        }
        nested.checker = checker
        await checker.check(now: now)
        #expect(nested.requests == 1)
    }

    @Test func manualFailureIsReported() async {
        let releases = FakeReleases(tag: "v1.0.0")
        await releases.setOffline(true)
        let checker = makeChecker(releases)
        await checker.check(now: now)
        #expect(checker.status == .failed)
    }

    @Test func automaticCheckCanBeTurnedOff() async {
        let releases = FakeReleases(tag: "v1.0.0")
        makeChecker(releases).setChecksAutomatically(false)
        let relaunched = makeChecker(releases)
        await relaunched.checkIfDue(now: now)
        #expect(await releases.requests == 0)

        await relaunched.check(now: now)
        #expect(relaunched.newVersion == "1.0.0")
    }
}
