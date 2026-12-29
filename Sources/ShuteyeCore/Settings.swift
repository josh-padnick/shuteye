import Foundation

/// The charge at which Shuteye stops keeping a Mac on battery awake.
public enum BatteryFloor: Int, CaseIterable, Sendable {
    case never = 0
    case five = 5
    case ten = 10
    case twenty = 20

    public var percent: Int? { self == .never ? nil : rawValue }

    public var title: String {
        percent.map { "\($0)%" } ?? "Never"
    }
}

public struct ShuteyeSettings: Equatable, Sendable {
    public var mode: SleepMode
    public var batteryFloor: BatteryFloor

    public init(mode: SleepMode, batteryFloor: BatteryFloor) {
        self.mode = mode
        self.batteryFloor = batteryFloor
    }

    public static let defaults = ShuteyeSettings(mode: .normal, batteryFloor: .ten)
}

/// Persists settings in user defaults. Missing or corrupt values fall back to defaults.
public struct SettingsStore {
    private enum Key {
        static let mode = "mode"
        static let batteryFloor = "batteryFloor"
        static let holdsLid = "holdsLid"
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
                ?? fallback.batteryFloor
        )
    }

    public func save(_ settings: ShuteyeSettings) {
        defaults.set(settings.mode.rawValue, forKey: Key.mode)
        defaults.set(settings.batteryFloor.rawValue, forKey: Key.batteryFloor)
    }

    /// Whether Shuteye has told macOS to ignore the lid. That setting outlives the app, so if
    /// Shuteye crashes, the next launch uses this to know it has something to undo.
    public var holdsLid: Bool {
        get { defaults.bool(forKey: Key.holdsLid) }
        nonmutating set { defaults.set(newValue, forKey: Key.holdsLid) }
    }
}
