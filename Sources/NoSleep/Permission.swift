import Foundation
import NoSleepCore
import Observation

/// Installs and removes the sudoers rule through the macOS administrator prompt.
@MainActor
@Observable
final class Permission {
    private(set) var isInstalled = Permission.ruleExists
    private(set) var isPrompting = false

    private static var ruleExists: Bool {
        FileManager.default.fileExists(atPath: SudoersRule.path)
    }

    func refresh() {
        isInstalled = Self.ruleExists
    }

    func install(completion: @escaping @MainActor (Bool) -> Void) {
        guard let rule = SudoersRule.forCurrentUser() else { return completion(false) }
        runAsAdministrator(
            rule.installScript,
            prompt: "NoSleep needs permission to keep your Mac awake with the lid closed.",
            completion: completion)
    }

    func remove(completion: @escaping @MainActor (Bool) -> Void) {
        runAsAdministrator(
            SudoersRule.removeScript,
            prompt: "NoSleep will remove its permission to change the sleep setting.",
            completion: completion)
    }

    private func runAsAdministrator(
        _ script: String, prompt: String, completion: @escaping @MainActor (Bool) -> Void
    ) {
        guard !isPrompting else { return }
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/osascript")
        process.arguments = [
            "-e", "on run argv",
            "-e",
            "do shell script (item 1 of argv) with prompt (item 2 of argv) with administrator privileges",
            "-e", "end run",
            script, prompt,
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { process in
            let succeeded = process.terminationStatus == 0
            Task { @MainActor in
                self.isPrompting = false
                self.refresh()
                completion(succeeded)
            }
        }
        do {
            try process.run()
            isPrompting = true
        } catch {
            completion(false)
        }
    }
}
