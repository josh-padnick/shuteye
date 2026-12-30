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
    /// Someone else is using the Mac through fast user switching, and expects its lid to work.
    case otherUser = 6
}

/// Claims on keeping a shut Mac awake, normally just the app's. Each has to be renewed, so if the
/// app crashes or hangs its claim runs out by itself.
public struct LidLease: Sendable {
    /// Long enough to outlast a badly overloaded Mac, short enough to matter if the app is gone.
    public static let duration: TimeInterval = 30
    /// How long a claim lasts once its holder is gone, so that updating or restarting the app or
    /// the helper doesn't put a shut Mac to sleep in the middle of its work.
    public static let handoff: TimeInterval = 10
    static let maximumClients = 8

    private var expiries: [UUID: TimeInterval] = [:]
    /// Whether the Mac should be put to sleep if the lease ends while the lid is shut and it's
    /// plugged in. The app says no when an external display would keep it awake anyway.
    public private(set) var sleepsIfShut = false

    public init() {}

    public mutating func renew(by client: UUID, sleepsIfShut: Bool, at now: TimeInterval) {
        expiries = expiries.filter { $0.value > now }
        guard expiries[client] != nil || expiries.count < Self.maximumClients else { return }
        expiries[client] = now + Self.duration
        self.sleepsIfShut = sleepsIfShut
    }

    /// Carries on a hold found already in place, in case its app is still running.
    public mutating func adopt(at now: TimeInterval) {
        expiries[UUID()] = now + Self.handoff
    }

    /// Ends one client's claim after the handoff, without affecting any other's.
    public mutating func end(by client: UUID, at now: TimeInterval) {
        if let expiry = expiries[client] {
            expiries[client] = min(expiry, now + Self.handoff)
        }
    }

    public func isActive(at now: TimeInterval) -> Bool {
        expiries.values.contains { $0 > now }
    }
}

/// Reasons to let a Mac sleep that no setting can turn off. `pmset disablesleep` also blocks
/// macOS's own low battery and overheating sleep, so the helper has to stand in for them.
public enum LidSafety {
    public static let batteryFloor = 5

    public static func refusal(power: PowerStatus, isTooHot: Bool, isOwnerPresent: Bool) -> LidHold? {
        if !isOwnerPresent {
            return .otherUser
        }
        if isTooHot {
            return .tooHot
        }
        if power.isOnBattery, (power.batteryPercent ?? 0) <= batteryFloor {
            return .lowBattery
        }
        return nil
    }
}
