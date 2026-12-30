import Foundation

/// The charge at which Shuteye stops keeping a Mac on battery awake. There's no "never": keeping
/// a shut Mac awake also turns off the sleep macOS would use to protect an empty battery.
public enum BatteryFloor: Int, CaseIterable, Sendable {
    case five = 5
    case ten = 10
    case twenty = 20

    public var percent: Int { rawValue }
    public var title: String { "\(percent)%" }
}

public struct ShuteyeSettings: Equatable, Sendable {
    public var mode: SleepMode
    public var batteryFloor: BatteryFloor
    public var checksForUpdates: Bool

    public init(mode: SleepMode, batteryFloor: BatteryFloor, checksForUpdates: Bool = true) {
        self.mode = mode
        self.batteryFloor = batteryFloor
        self.checksForUpdates = checksForUpdates
    }

    public static let defaults = ShuteyeSettings(mode: .normal, batteryFloor: .ten)
}

/// Persists settings in user defaults. Missing or corrupt values fall back to defaults.
public struct SettingsStore {
    private enum Key {
        static let mode = "mode"
        static let batteryFloor = "batteryFloor"
        static let checksForUpdates = "checksForUpdates"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> ShuteyeSettings {
        let fallback = ShuteyeSettings.defaults
        return ShuteyeSettings(
            mode: defaults.string(forKey: Key.mode).flatMap(SleepMode.init(rawValue:)) ?? fallback.mode,
            batteryFloor: (defaults.object(forKey: Key.batteryFloor) as? Int).flatMap(BatteryFloor.init(rawValue:))
                ?? fallback.batteryFloor,
            checksForUpdates: defaults.object(forKey: Key.checksForUpdates) as? Bool ?? fallback.checksForUpdates
        )
    }

    public func save(_ settings: ShuteyeSettings) {
        defaults.set(settings.mode.rawValue, forKey: Key.mode)
        defaults.set(settings.batteryFloor.rawValue, forKey: Key.batteryFloor)
        defaults.set(settings.checksForUpdates, forKey: Key.checksForUpdates)
    }
}
