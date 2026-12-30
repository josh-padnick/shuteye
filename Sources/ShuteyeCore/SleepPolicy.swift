/// Where the Mac's power is coming from.
public struct PowerStatus: Equatable, Sendable {
    public var isOnBattery: Bool
    /// Charge from 0 to 100, or nil when there's no battery or its charge can't be read.
    public var batteryPercent: Int?

    public init(isOnBattery: Bool, batteryPercent: Int?) {
        self.isOnBattery = isOnBattery
        self.batteryPercent = batteryPercent
    }

    public static let pluggedIn = PowerStatus(isOnBattery: false, batteryPercent: nil)
    /// Assumes the worst, so a battery that can't be read isn't run flat.
    public static let unknown = PowerStatus(isOnBattery: true, batteryPercent: nil)
}

/// The kinds of sleep to hold off right now.
public struct SleepHold: Equatable, Sendable {
    public var idle: Bool
    public var lid: Bool

    public init(idle: Bool, lid: Bool) {
        self.idle = idle
        self.lid = lid
    }

    public static let none = SleepHold(idle: false, lid: false)
}

/// Turns the chosen mode and the state of the battery into what to hold off.
public enum SleepPolicy {
    /// Whether a low battery is overriding a mode that would keep the Mac awake.
    public static func isPaused(settings: ShuteyeSettings, power: PowerStatus) -> Bool {
        guard settings.mode != .normal, power.isOnBattery, let floor = settings.batteryFloor.percent else { return false }
        guard let percent = power.batteryPercent else { return true }
        return percent <= floor
    }

    public static func hold(settings: ShuteyeSettings, power: PowerStatus) -> SleepHold {
        if isPaused(settings: settings, power: power) {
            return .none
        }
        return switch settings.mode {
        case .normal: .none
        case .awakeWhileOpen: SleepHold(idle: true, lid: false)
        case .awakeWhenClosed: SleepHold(idle: true, lid: true)
        }
    }
}
