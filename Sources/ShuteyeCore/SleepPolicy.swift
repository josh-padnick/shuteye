import ShuteyeLid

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
        guard settings.mode != .normal, power.isOnBattery else { return false }
        guard let percent = power.batteryPercent else { return true }
        return percent <= settings.batteryFloor.percent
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
