import Foundation

/// Child process that acts when this process exits for any reason, unless disarmed first.
@MainActor
final class Watchdog {
    private let process = Process()
    private let lifeline = Pipe()

    /// The command must treat the end of its input as the trigger, and any input as disarming.
    init(command: [String]) throws {
        process.executableURL = URL(filePath: command[0])
        process.arguments = Array(command.dropFirst())
        process.standardInput = lifeline
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        _ = fcntl(lifeline.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
    }

    func disarm() {
        try? lifeline.fileHandleForWriting.write(contentsOf: Data([0]))
        trigger()
    }

    func trigger() {
        try? lifeline.fileHandleForWriting.close()
    }
}
