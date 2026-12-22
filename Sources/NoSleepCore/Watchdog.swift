import Foundation

/// Child process that runs a command when this process exits for any reason.
@MainActor
final class Watchdog {
    private let process = Process()
    let lifeline = Pipe()

    init(command: [String]) throws {
        process.executableURL = URL(filePath: "/bin/sh")
        // `read` blocks until the parent's end of the pipe closes.
        process.arguments = ["-c", #"read -r _; exec "$@""#, "sh"] + command
        process.standardInput = lifeline
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    func disarm() {
        process.terminate()
        process.waitUntilExit()
    }
}
