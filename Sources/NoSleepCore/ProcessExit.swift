import Foundation

extension Process {
    /// Signalled on exit. Waiting on it does not run the run loop, unlike `waitUntilExit`.
    func makeExitSignal() -> DispatchSemaphore {
        let exited = DispatchSemaphore(value: 0)
        terminationHandler = { _ in exited.signal() }
        return exited
    }
}
