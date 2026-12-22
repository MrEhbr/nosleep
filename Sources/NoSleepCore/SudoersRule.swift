import Foundation

/// Lets one user run the two `pmset disablesleep` commands without a password.
public struct SudoersRule: Sendable {
    public static let path = "/etc/sudoers.d/nosleep"

    public let text: String

    /// Returns `nil` for user names special to sudoers or the shell.
    public init?(user: String) {
        guard user != "ALL", user.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_.\-]*/) != nil else {
            return nil
        }
        let command = "/usr/bin/pmset -a disablesleep"
        text = "\(user) ALL=(root) NOPASSWD: \(command) 0, \(command) 1"
    }

    public static func forCurrentUser() -> SudoersRule? {
        guard let entry = getpwuid(getuid()) else { return nil }
        return SudoersRule(user: String(cString: entry.pointee.pw_name))
    }

    /// Shell script for root. sudo ignores files whose names contain a dot.
    public var installScript: String {
        """
        set -e
        umask 077
        file=$(/usr/bin/mktemp /etc/sudoers.d/.nosleep.XXXXXX)
        trap '/bin/rm -f "$file"' EXIT
        /usr/bin/printf '%s\\n' '\(text)' > "$file"
        /usr/sbin/visudo -csf "$file"
        /usr/sbin/chown root:wheel "$file"
        /bin/chmod 0440 "$file"
        /bin/mv -f "$file" \(Self.path)
        """
    }

    /// Shell script for root. Restores normal sleep before removing the rule.
    public static let removeScript = """
        set -e
        /usr/bin/pmset -a disablesleep 0
        /bin/rm -f \(path)
        """
}
