import Foundation

/// Whether the Mac is being kept awake with its lid shut, and if not, why.
public enum LidHold: Int, Sendable {
    case held = 1
    case lowBattery = 2
    case tooHot = 3
    /// macOS didn't accept the setting.
    case failed = 4
    /// The helper isn't installed or didn't answer.
    case unavailable = 5
}

/// The app's claim on keeping a shut Mac awake. It has to be renewed, so if the app crashes or
/// hangs the claim runs out by itself.
public struct LidLease: Sendable {
    /// Long enough to outlast a badly overloaded Mac, short enough to matter if the app is gone.
    public static let duration: TimeInterval = 30

    private var holder: UUID?
    private var expiry: TimeInterval = 0
    /// Whether the Mac should be put to sleep if the lease ends while the lid is shut. False when
    /// macOS itself would stay awake, because it's plugged in with an external display.
    public private(set) var sleepsIfShut = true

    public init() {}

    public mutating func renew(by client: UUID, sleepsIfShut: Bool, at now: TimeInterval) {
        holder = client
        expiry = now + Self.duration
        self.sleepsIfShut = sleepsIfShut
    }

    /// Ends the lease, unless another client has taken it over since.
    public mutating func end(by client: UUID) {
        if holder == client {
            holder = nil
        }
    }

    public func isActive(at now: TimeInterval) -> Bool {
        holder != nil && now < expiry
    }
}

/// Reasons to let a Mac sleep that no setting can turn off. `pmset disablesleep` also blocks
/// macOS's own low battery and overheating sleep, so the helper has to stand in for them.
public enum LidSafety {
    public static let batteryFloor = 5

    public static func refusal(power: PowerStatus, isTooHot: Bool) -> LidHold? {
        if isTooHot {
            return .tooHot
        }
        if power.isOnBattery, (power.batteryPercent ?? 0) <= batteryFloor {
            return .lowBattery
        }
        return nil
    }
}
