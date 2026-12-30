import AppKit
import ShuteyeCore
import ShuteyeSystem
import os

/// Keeps the Mac's sleep behavior matched to the chosen mode.
@MainActor
final class ShuteyeEngine {
    private static let log = Logger(subsystem: "app.shuteye.Shuteye", category: "engine")
    /// Well within `LidLease.duration`, and often enough to notice the lid or displays changing
    /// even if macOS never says so.
    private static let lidRenewalInterval: TimeInterval = 2

    private let store: SettingsStore
    private let lidClient = LidClient()
    private var power: PowerMonitor?
    private var lidObserver: LidObserver?
    private var idleActivity: NSObjectProtocol?
    private var lidTimer: Timer?
    /// Whether the display has been turned off because the Mac is shut with no other screen.
    private var isShutAway = false
    /// False while another user is using the Mac through fast user switching.
    private var isSessionActive = true

    private(set) var settings: ShuteyeSettings
    /// The helper's latest answer, or nil if it hasn't been asked or hasn't answered yet.
    private(set) var lidHold: LidHold?

    /// Called whenever something the menu or menu bar icon shows may have changed.
    var onChange: (() -> Void)?

    init(store: SettingsStore) {
        self.store = store
        settings = store.load()
    }

    var powerStatus: PowerStatus { power?.status ?? .unknown }
    var isPaused: Bool { SleepPolicy.isPaused(settings: settings, power: powerStatus) }

    func start() {
        let power = PowerMonitor { [weak self] in self?.apply() }
        power.start()
        self.power = power

        let lidObserver = LidObserver { [weak self] in self?.lidChanged(isClosed: $0) }
        if !lidObserver.start() {
            Self.log.error("can't watch the lid")
        }
        self.lidObserver = lidObserver

        NotificationCenter.default.addObserver(
            self, selector: #selector(systemChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(systemChanged), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screensWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionResigned), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(
            self, selector: #selector(sessionActivated), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        apply()
    }

    /// Hands sleep back to macOS.
    func stop() {
        hold(.none)
    }

    func update(_ change: (inout ShuteyeSettings) -> Void) {
        change(&settings)
        store.save(settings)
        apply()
    }

    @objc private func systemChanged() {
        apply()
    }

    /// Something such as a Bluetooth mouse can wake the display of a shut Mac, which would also
    /// call off the wait before it locks. Forgetting that it was turned off turns it off again.
    @objc private func screensWoke() {
        isShutAway = false
        apply()
    }

    @objc private func sessionResigned() {
        isSessionActive = false
        apply()
    }

    @objc private func sessionActivated() {
        isSessionActive = true
        apply()
    }

    private func apply() {
        var wanted = SleepPolicy.hold(settings: settings, power: powerStatus)
        // Someone else at the Mac expects closing it to work as usual.
        wanted.lid = wanted.lid && isSessionActive
        hold(wanted)
        onChange?()
    }

    // MARK: Holding off sleep

    private func hold(_ wanted: SleepHold) {
        holdIdle(wanted.idle)
        if wanted.lid {
            holdLid()
        } else {
            releaseLid()
        }
    }

    private func holdIdle(_ isHeld: Bool) {
        guard isHeld != (idleActivity != nil) else { return }
        if let idleActivity {
            ProcessInfo.processInfo.endActivity(idleActivity)
            self.idleActivity = nil
        } else {
            // Lets the display dim and sleep, and keeps App Nap from slowing `lidTimer`.
            // macOS releases it by itself if Shuteye crashes.
            idleActivity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Shuteye is keeping this Mac awake")
        }
        Self.log.notice("idle sleep \(isHeld ? "held off" : "allowed", privacy: .public)")
    }

    private func holdLid() {
        if lidTimer == nil {
            let timer = Timer(timeInterval: Self.lidRenewalInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.power?.refresh()
                    self?.maintainLid()
                }
            }
            timer.tolerance = 0.5
            // Common modes, so it keeps going while the menu is open.
            RunLoop.main.add(timer, forMode: .common)
            lidTimer = timer
        }
        maintainLid()
    }

    private func maintainLid() {
        // Reading the battery may have just released the lid.
        guard lidTimer != nil else { return }
        // Plugged in with an external display, macOS stays awake with the lid shut by itself.
        let staysAwakeAnyway = Self.hasExternalDisplay && !powerStatus.isOnBattery
        lidClient.renew(sleepsIfShutAfterwards: !staysAwakeAnyway) { [weak self] in self?.lidHoldChanged(to: $0) }
        turnOffDisplayIfShutAway()
    }

    private func lidHoldChanged(to hold: LidHold) {
        // An answer can arrive after the lid was released.
        guard lidTimer != nil, hold != lidHold else { return }
        lidHold = hold
        Self.log.notice("lid hold: \(String(describing: hold), privacy: .public)")
        onChange?()
    }

    private func releaseLid() {
        guard let lidTimer else { return }
        lidTimer.invalidate()
        self.lidTimer = nil
        lidHold = nil
        isShutAway = false
        lidClient.end()
        Self.log.notice("lid hold: released")
    }

    // MARK: Lid

    private func lidChanged(isClosed: Bool) {
        Self.log.notice("lid \(isClosed ? "closed" : "open", privacy: .public)")
        maintainLid()
    }

    /// Turns the display off once the Mac is shut with no other screen, so it locks on the same
    /// terms as if it had slept. Checking the current state, rather than relying on the lid
    /// closing, also covers undocking a Mac that was already shut.
    private func turnOffDisplayIfShutAway() {
        guard PowerRoot.isLidClosed, !Self.hasExternalDisplay else {
            isShutAway = false
            return
        }
        if !isShutAway {
            Self.log.notice("shut with no external display, turning the display off")
            // If it can't be, the next check tries again.
            isShutAway = sleepDisplay()
        }
    }

    private func sleepDisplay() -> Bool {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        process.currentDirectoryURL = URL(filePath: "/")
        do {
            try process.run()
            return true
        } catch {
            Self.log.error("can't turn off the display: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private static var hasExternalDisplay: Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return false }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }
}
