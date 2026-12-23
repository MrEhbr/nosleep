import Foundation
import IOKit.ps

/// Calls `onChange` when the Mac switches between external power and battery.
@MainActor
final class PowerSourceMonitor {
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func start() {
        let source = IOPSCreateLimitedPowerNotification(
            { context in
                guard let context else { return }
                let monitor = Unmanaged<PowerSourceMonitor>.fromOpaque(context)
                    .takeUnretainedValue()
                MainActor.assumeIsolated { monitor.onChange() }
            }, Unmanaged.passUnretained(self).toOpaque())
        guard let source = source?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
}
