import Foundation
import Testing

@testable import NoSleepCore

struct SudoersRuleTests {
    @Test func ruleAllowsOnlyTheTwoCommands() throws {
        let rule = try #require(SudoersRule(user: "sam"))
        #expect(
            rule.text
                == "sam ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
        )
    }

    @Test(arguments: ["", "a b", "x'; rm", "ALL,sam", "%admin", "a\nb", "$(id)", "#0", "ALL"])
    func rejectsUnsafeUserNames(user: String) {
        #expect(SudoersRule(user: user) == nil)
    }

    @Test func strictVisudoAcceptsCurrentUserRule() throws {
        let rule = try #require(SudoersRule.forCurrentUser())
        #expect(try passesStrictVisudo(rule))
    }

    @Test func strictVisudoRejectsNameReadAsAlias() throws {
        let rule = try #require(SudoersRule(user: "BOB"))
        #expect(try !passesStrictVisudo(rule))
    }

    @Test func installScriptWritesReadOnlyRule() throws {
        let rule = try #require(SudoersRule.forCurrentUser())
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(try runAsUser(rule.installScript, in: directory))

        let file = directory.appending(path: "nosleep").path
        #expect(try String(contentsOfFile: file, encoding: .utf8) == rule.text + "\n")
        let mode = try FileManager.default.attributesOfItem(atPath: file)[.posixPermissions] as? Int
        #expect(mode == 0o440)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["nosleep"])
    }

    @Test func installScriptLeavesNothingWhenRuleIsInvalid() throws {
        let rule = try #require(SudoersRule(user: "BOB"))
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(try !runAsUser(rule.installScript, in: directory))
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    @Test(arguments: [true, false])
    func removeScriptKeepsRuleUnlessSleepIsRestored(restores: Bool) throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "nosleep")
        try Data().write(to: file)
        #expect(
            try runAsUser(SudoersRule.removeScript, in: directory, restores: restores) == restores)
        #expect(FileManager.default.fileExists(atPath: file.path) == !restores)
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "nosleep-rules-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Runs a root script on `directory`, with `chown` and `pmset` replaced by stand-ins.
    private func runAsUser(
        _ script: String, in directory: URL, restores: Bool = true
    ) throws -> Bool {
        let local =
            script
            .replacing("/etc/sudoers.d", with: directory.path)
            .replacing("/usr/sbin/chown root:wheel", with: "/usr/bin/true")
            .replacing(
                "\n/usr/bin/pmset -a disablesleep 0\n",
                with: restores ? "\n/usr/bin/true\n" : "\n/usr/bin/false\n")
        try #require(!local.contains("/etc/"))
        return try succeeds("/bin/sh", ["-c", local])
    }

    private func passesStrictVisudo(_ rule: SudoersRule) throws -> Bool {
        let file = FileManager.default.temporaryDirectory
            .appending(path: "nosleep-sudoers-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try (rule.text + "\n").write(to: file, atomically: true, encoding: .utf8)

        return try succeeds("/usr/sbin/visudo", ["-csf", file.path])
    }

    private func succeeds(_ path: String, _ arguments: [String]) throws -> Bool {
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}
