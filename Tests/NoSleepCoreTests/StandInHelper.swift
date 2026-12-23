import Foundation

/// Stand-in for the helper: acts when its input ends without a disarming byte.
struct StandInHelper {
    struct TimedOut: Error {}

    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "nosleep-helper-\(UUID().uuidString)")

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    var command: [String] {
        [
            "/bin/sh", "-c",
            #"[ "$(head -c 1 | wc -c)" -eq 0 ] && touch "$0/acted"; echo "$1" > "$0/hold"; touch "$0/ended""#,
            directory.path,
        ]
    }

    /// The hold number it was started with, once it has ended.
    var hold: UInt64? {
        let text = try? String(contentsOf: directory.appending(path: "hold"), encoding: .utf8)
        return text.flatMap { UInt64($0.trimmingCharacters(in: .newlines)) }
    }

    /// Returns whether the helper acted.
    func waitForEnd() async throws -> Bool {
        for _ in 0..<100 {
            if exists("ended") { return exists("acted") }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw TimedOut()
    }

    func remove() { try? FileManager.default.removeItem(at: directory) }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: directory.appending(path: name).path)
    }
}
