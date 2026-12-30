import Foundation
import ShuteyeCore
import ShuteyeSystem
import SystemConfiguration
import os

/// Keeps `pmset disablesleep` on exactly as long as the app holds a lease and it's safe to.
@MainActor
final class LidService {
    private static let log = Logger(subsystem: "app.shuteye.Shuteye", category: "helper")
    private static let checkInterval: TimeInterval = 5

    /// The one account the helper works for.
    private let owner: uid_t
    private var lease = LidLease()
    /// Whether the helper may have turned sleep off. Stays true until macOS confirms it's back on.
    private var mayHaveDisabledSleep = false
    /// Set when a hold ends, until sleep is back on and a shut Mac can be put to sleep.
    private var owesSleep = false
    private var isOverheated = false
    private var lastAttempt: (isDisabled: Bool, time: TimeInterval)?
    private var lastHold: LidHold?
    private var timer: Timer?

    init(owner: uid_t) {
        self.owner = owner
    }

    /// `disablesleep` survives a crash and even a restart. If it's on, give an app that's still
    /// running a chance to renew before turning it off.
    func start() {
        if PowerRoot.isSleepDisabled != false {
            Self.log.notice("sleep was already disabled")
            mayHaveDisabledSleep = true
            lease.adopt(at: Self.now)
        }
        update()
    }

    func renew(by client: UUID, sleepsIfShut: Bool) -> LidHold {
        lease.renew(by: client, sleepsIfShut: sleepsIfShut, at: Self.now)
        return update()
    }

    func end(by client: UUID) {
        lease.end(by: client, at: Self.now)
        update()
    }

    /// For when the helper itself is being stopped.
    func stop() {
        if mayHaveDisabledSleep || PowerRoot.isSleepDisabled != false, !PowerSettings.setSleepDisabled(false) {
            Self.log.error("couldn't turn sleep back on")
        }
    }

    /// Doesn't advance while the Mac sleeps, so a lease can't run out during it.
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @discardableResult
    private func update() -> LidHold {
        let power = PowerStatus.current() ?? .unknown
        let refusal = LidSafety.refusal(power: power, isTooHot: checkHeat(), isOwnerPresent: isOwnerPresent)
        let isWanted = lease.isActive(at: Self.now)
        let hold: LidHold

        if isWanted, refusal == nil {
            owesSleep = false
            mayHaveDisabledSleep = true
            hold = setSleepDisabled(true) ? .held : .failed
        } else {
            if lastHold == .held {
                owesSleep = true
            }
            if mayHaveDisabledSleep, setSleepDisabled(false) {
                mayHaveDisabledSleep = false
            }
            if owesSleep, !mayHaveDisabledSleep {
                owesSleep = false
                sleepIfShut(isOnBattery: power.isOnBattery)
            }
            hold = refusal ?? .failed
        }

        if hold != lastHold {
            Self.log.notice("lid hold: \(isWanted ? String(describing: hold) : "released", privacy: .public)")
            lastHold = hold
        }
        // Keep checking the lease, battery and heat, and retry a change that hasn't taken effect.
        scheduleChecks(isWanted || mayHaveDisabledSleep)
        return hold
    }

    /// Goes by what the kernel says rather than what was last asked for, since the two can differ.
    private func setSleepDisabled(_ isDisabled: Bool) -> Bool {
        if PowerRoot.isSleepDisabled == isDisabled {
            return true
        }
        // Renewals arrive faster than this. Don't pile up attempts that aren't working.
        if let lastAttempt, lastAttempt.isDisabled == isDisabled, Self.now < lastAttempt.time + Self.checkInterval {
            return false
        }
        lastAttempt = (isDisabled, Self.now)
        guard PowerSettings.setSleepDisabled(isDisabled) else {
            Self.log.error("pmset failed to set disablesleep \(isDisabled, privacy: .public)")
            return false
        }
        // Usually takes effect within this. If not, a later check picks it up.
        for _ in 0..<20 where PowerRoot.isSleepDisabled != isDisabled {
            usleep(25_000)
        }
        return PowerRoot.isSleepDisabled == isDisabled
    }

    /// Turning sleep back on doesn't make macOS look at the lid again, so a Mac that's already
    /// shut would keep running until it was opened. On battery macOS never stays awake shut,
    /// whatever the app last said, which may predate unplugging a dock.
    private func sleepIfShut(isOnBattery: Bool) {
        guard isOwnerPresent, PowerRoot.isLidClosed, isOnBattery || lease.sleepsIfShut else { return }
        Self.log.notice("lid is shut, sleeping now")
        if !PowerSettings.sleepNow() {
            Self.log.error("couldn't sleep")
        }
    }

    /// Once too hot, waits for the Mac to really cool down rather than waking it straight back up.
    private func checkHeat() -> Bool {
        switch ProcessInfo.processInfo.thermalState {
        case .critical: isOverheated = true
        case .nominal, .fair: isOverheated = false
        default: break
        }
        return isOverheated
    }

    /// Whether the owner is the one at the screen, locked or not, rather than another user or the
    /// login window.
    private var isOwnerPresent: Bool {
        var user: uid_t = 0
        guard SCDynamicStoreCopyConsoleUser(nil, &user, nil) != nil else { return false }
        return user == owner
    }

    private func scheduleChecks(_ isNeeded: Bool) {
        if !isNeeded {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: Self.checkInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { _ = self?.update() }
            }
        }
    }
}
