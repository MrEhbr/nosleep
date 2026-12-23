import Foundation
import Observation

@MainActor
@Observable
public final class Preferences {
    public var turnsOnAtLaunch: Bool {
        didSet { defaults.set(turnsOnAtLaunch, forKey: Key.turnsOnAtLaunch) }
    }
    public var turnsOnWhenPluggedIn: Bool {
        didSet { defaults.set(turnsOnWhenPluggedIn, forKey: Key.turnsOnWhenPluggedIn) }
    }
    public var turnsOffWhenUnplugged: Bool {
        didSet { defaults.set(turnsOffWhenUnplugged, forKey: Key.turnsOffWhenUnplugged) }
    }
    public var notifiesWhenStopped: Bool {
        didSet { defaults.set(notifiesWhenStopped, forKey: Key.notifiesWhenStopped) }
    }
    public var togglesWithClick: Bool {
        didSet { defaults.set(togglesWithClick, forKey: Key.togglesWithClick) }
    }
    public var colorsMenuBarIcon: Bool {
        didSet { defaults.set(colorsMenuBarIcon, forKey: Key.colorsMenuBarIcon) }
    }

    private enum Key {
        static let turnsOnAtLaunch = "turnsOnAtLaunch"
        static let turnsOnWhenPluggedIn = "turnsOnWhenPluggedIn"
        static let turnsOffWhenUnplugged = "turnsOffWhenUnplugged"
        static let notifiesWhenStopped = "notifiesWhenStopped"
        static let togglesWithClick = "togglesWithClick"
        static let colorsMenuBarIcon = "colorsMenuBarIcon"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        turnsOnAtLaunch = defaults.bool(forKey: Key.turnsOnAtLaunch)
        turnsOnWhenPluggedIn = defaults.bool(forKey: Key.turnsOnWhenPluggedIn)
        turnsOffWhenUnplugged = defaults.bool(forKey: Key.turnsOffWhenUnplugged)
        notifiesWhenStopped = defaults.bool(forKey: Key.notifiesWhenStopped)
        togglesWithClick = defaults.bool(forKey: Key.togglesWithClick)
        colorsMenuBarIcon = defaults.bool(forKey: Key.colorsMenuBarIcon)
    }
}
