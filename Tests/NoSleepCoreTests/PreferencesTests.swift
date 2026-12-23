import Foundation
import Testing

@testable import NoSleepCore

@MainActor
struct PreferencesTests {
    private static let switches: [ReferenceWritableKeyPath<Preferences, Bool>] = [
        \.turnsOnAtLaunch, \.turnsOnWhenPluggedIn, \.turnsOffWhenUnplugged, \.notifiesWhenStopped,
        \.togglesWithClick, \.colorsMenuBarIcon,
    ]

    @Test func eachSwitchStartsOffAndIsSavedSeparately() {
        for changed in Self.switches {
            let defaults = InMemoryDefaults()
            Preferences(defaults: defaults)[keyPath: changed] = true
            let reloaded = Preferences(defaults: defaults)
            for other in Self.switches {
                #expect(reloaded[keyPath: other] == (other == changed))
            }
        }
    }
}
