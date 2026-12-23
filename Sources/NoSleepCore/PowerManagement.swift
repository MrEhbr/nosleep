import Foundation
import IOKit

enum PowerManagement {
    /// The caller releases the returned object.
    static var rootDomain: io_service_t {
        IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    }

    /// Returns `nil` when the property is missing or cannot be read.
    static func flag(_ name: String) -> Bool? {
        let service = rootDomain
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, name as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool
    }
}
