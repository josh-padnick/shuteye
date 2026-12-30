import Foundation
import ShuteyeCore
import ShuteyeSystem
import os

/// Keeps `pmset disablesleep` on exactly as long as the app holds a lease and it's safe to.
@MainActor
final class LidService {
    private static let log = Logger(subsystem: "app.shuteye.Shuteye", category: "helper")
    private static let checkInterval: TimeInterval = 5

    private var lease = LidLease()
    private var isSleepDisabled = false
    private var timer: Timer?

    /// The setting survives a crash and even a restart, so start by undoing any left behind.
    func start() {
        if PowerRoot.isSleepDisabled != false {
            Self.log.notice("clearing a leftover setting")
            isSleepDisabled = true
        }
        update()
    }

    func renew(by client: UUID, sleepsIfShut: Bool) -> LidHold {
        lease.renew(by: client, sleepsIfShut: sleepsIfShut, at: Self.now)
        return update()
    }

    func end(by client: UUID) {
        lease.end(by: client)
        update()
    }

    /// For when the helper itself is being stopped.
    func stop() {
        lease = LidLease()
        if isSleepDisabled, !PowerSettings.setSleepDisabled(false) {
            Self.log.error("couldn't turn sleep back on")
        }
    }

    /// Doesn't advance while the Mac sleeps, so a lease can't run out during it.
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @discardableResult
    private func update() -> LidHold {
        let isWanted = lease.isActive(at: Self.now)
        let refusal = LidSafety.refusal(
            power: PowerStatus.current() ?? .unknown, isTooHot: ProcessInfo.processInfo.thermalState == .critical)
        let shouldDisable = isWanted && refusal == nil

        if shouldDisable != isSleepDisabled {
            if PowerSettings.setSleepDisabled(shouldDisable) {
                isSleepDisabled = shouldDisable
                Self.log.notice(
                    "shut Mac \(shouldDisable ? "stays awake" : "sleeps", privacy: .public), refusal: \(refusal?.rawValue ?? 0, privacy: .public)"
                )
                if !shouldDisable {
                    sleepIfShut()
                }
            } else {
                Self.log.error("macOS didn't accept disablesleep \(shouldDisable, privacy: .public)")
            }
        }
        // Keep checking the lease, battery and heat, and retry a change that failed.
        scheduleChecks(isWanted || isSleepDisabled)
        return refusal ?? (isSleepDisabled ? .held : .failed)
    }

    /// Turning sleep back on doesn't make macOS look at the lid again, so a Mac that's already
    /// shut would keep running until it was opened.
    private func sleepIfShut() {
        guard lease.sleepsIfShut, PowerRoot.isLidClosed else { return }
        Self.log.notice("lid is shut, sleeping now")
        if !PowerSettings.sleepNow() {
            Self.log.error("couldn't sleep")
        }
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
