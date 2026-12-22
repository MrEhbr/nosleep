import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct WatchdogTests {
    private let marker = FileManager.default.temporaryDirectory
        .appending(path: "nosleep-watchdog-\(UUID().uuidString)")

    private var markerExists: Bool { FileManager.default.fileExists(atPath: marker.path) }

    @Test func runsCommandWhenLifelineCloses() async throws {
        defer { try? FileManager.default.removeItem(at: marker) }
        let watchdog = try Watchdog(command: ["/usr/bin/touch", marker.path])
        try await Task.sleep(for: .milliseconds(200))
        #expect(!markerExists)

        try watchdog.lifeline.fileHandleForWriting.close()
        for _ in 0..<50 where !markerExists {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(markerExists)
    }

    @Test func disarmedWatchdogNeverRunsCommand() async throws {
        let watchdog = try Watchdog(command: ["/usr/bin/touch", marker.path])
        watchdog.disarm()
        try watchdog.lifeline.fileHandleForWriting.close()
        try await Task.sleep(for: .milliseconds(300))
        #expect(!markerExists)
    }
}
