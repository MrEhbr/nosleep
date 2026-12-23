import notify

/// Identifies the newest hold to the helpers of earlier ones, across processes.
/// The value is 0 until a hold starts, and again once no process has the name open.
@MainActor
final class HoldCounter {
    static let defaultName = "local.nosleep.lid-hold"

    private let token: Int32

    init(name: String = defaultName) {
        var token: Int32 = 0
        notify_register_check(name, &token)
        self.token = token
    }

    isolated deinit { notify_cancel(token) }

    var value: UInt64 {
        var value: UInt64 = 0
        notify_get_state(token, &value)
        return value
    }

    func advance() {
        notify_set_state(token, .random(in: 1...UInt64.max))
    }

    func hasPassed(_ earlier: UInt64) -> Bool {
        value != 0 && value != earlier
    }
}
