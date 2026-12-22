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

    private func passesStrictVisudo(_ rule: SudoersRule) throws -> Bool {
        let file = FileManager.default.temporaryDirectory
            .appending(path: "nosleep-sudoers-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try (rule.text + "\n").write(to: file, atomically: true, encoding: .utf8)

        let visudo = Process()
        visudo.executableURL = URL(filePath: "/usr/sbin/visudo")
        visudo.arguments = ["-csf", file.path]
        visudo.standardOutput = FileHandle.nullDevice
        visudo.standardError = FileHandle.nullDevice
        try visudo.run()
        visudo.waitUntilExit()
        return visudo.terminationStatus == 0
    }
}
