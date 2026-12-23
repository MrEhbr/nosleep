import Foundation
import IOKit.ps

public struct SystemConditions: Equatable, Sendable {
    /// Charge from 0 to 100, or `nil` on external power or without a battery.
    public var dischargingBatteryPercent: Int?
    public var isOverheating: Bool
    /// Whether `pmset disablesleep` is on.
    public var isSleepDisabled: Bool

    public init(
        dischargingBatteryPercent: Int?, isOverheating: Bool, isSleepDisabled: Bool = false
    ) {
        self.dischargingBatteryPercent = dischargingBatteryPercent
        self.isOverheating = isOverheating
        self.isSleepDisabled = isSleepDisabled
    }

    public var isOnBattery: Bool { dischargingBatteryPercent != nil }

    public static func current() -> SystemConditions {
        let thermalState = ProcessInfo.processInfo.thermalState
        return SystemConditions(
            dischargingBatteryPercent: readDischargingBatteryPercent(),
            isOverheating: thermalState == .serious || thermalState == .critical,
            isSleepDisabled: PowerManagement.flag("SleepDisabled") == true
        )
    }

    private static func readDischargingBatteryPercent() -> Int? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let source = IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String
        guard source == kIOPSBatteryPowerValue else { return nil }

        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        return sources.lazy.compactMap { source -> Int? in
            guard
                let details = IOPSGetPowerSourceDescription(info, source)?
                    .takeUnretainedValue() as? [String: Any],
                details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let charge = details[kIOPSCurrentCapacityKey] as? Int,
                let capacity = details[kIOPSMaxCapacityKey] as? Int,
                capacity > 0
            else { return nil }
            return charge * 100 / capacity
        }.first
    }
}
