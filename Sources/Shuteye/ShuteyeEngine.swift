import AppKit
import ShuteyeCore
import os

/// Keeps the Mac's sleep behavior matched to the chosen mode.
@MainActor
final class ShuteyeEngine {
    private static let log = Logger(subsystem: "app.shuteye.Shuteye", category: "engine")
    /// macOS resets the lid setting after waking and when displays or power change, sometimes a
    /// moment after announcing it, so it's also repeated this often.
    private static let lidRefreshInterval: TimeInterval = 2

    private let store: SettingsStore
    private let lid = LidControl()
    private var power: PowerMonitor?
    private var lidObserver: LidObserver?
    private var idleActivity: NSObjectProtocol?
    private var lidTimer: Timer?
    /// Whether the Mac is running shut with no other screen, as of the last check.
    private var isShutAway = false

    private(set) var settings: ShuteyeSettings
    /// Set when macOS refuses to ignore the lid.
    private(set) var lidControlFailed = false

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

        let lidObserver = LidObserver { [weak self] in self?.lidChanged($0) }
        if !lidObserver.start() {
            Self.log.error("can't watch the lid")
        }
        self.lidObserver = lidObserver

        NotificationCenter.default.addObserver(
            self, selector: #selector(systemChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(systemChanged), name: name, object: nil)
        }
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

    private func apply() {
        hold(SleepPolicy.hold(settings: settings, power: powerStatus))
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
            store.holdsLid = true
            let timer = Timer(timeInterval: Self.lidRefreshInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.power?.refresh()
                    self?.maintainLid()
                }
            }
            timer.tolerance = 0.5
            // Common modes, so it keeps going while the menu is open.
            RunLoop.main.add(timer, forMode: .common)
            lidTimer = timer
            Self.log.notice("lid sleep held off")
        }
        maintainLid()
    }

    private func maintainLid() {
        // Reading the battery may have just released the lid.
        guard lidTimer != nil else { return }
        assertLid()
        turnOffDisplayIfShutAway()
    }

    private func assertLid() {
        let failed = !lid.setIgnoresLid(true)
        guard failed != lidControlFailed else { return }
        lidControlFailed = failed
        if failed {
            Self.log.error("macOS refused to ignore the lid")
        }
        onChange?()
    }

    /// Does nothing unless Shuteye, in this run or one that crashed, changed the lid setting:
    /// macOS may have its own reason to ignore the lid, such as an external display.
    private func releaseLid() {
        lidTimer?.invalidate()
        lidTimer = nil
        isShutAway = false
        lidControlFailed = false
        guard store.holdsLid else { return }
        if lid.setIgnoresLid(false) {
            store.holdsLid = false
            Self.log.notice("lid sleep allowed")
        } else {
            Self.log.error("macOS refused to go back to sleeping when the lid closes")
        }
    }

    // MARK: Lid

    private func lidChanged(_ event: LidObserver.Event) {
        Self.log.notice(
            "lid \(event.isClosed ? "closed" : "open", privacy: .public), causes sleep: \(event.causesSleep, privacy: .public)")
        maintainLid()
    }

    /// Turns the display off once the Mac is shut with no other screen, so it locks on the same
    /// terms as if it had slept. Checking the current state, rather than relying on the lid
    /// closing, also covers undocking a Mac that was already shut.
    private func turnOffDisplayIfShutAway() {
        let wasShutAway = isShutAway
        isShutAway = LidControl.isLidClosed && !Self.hasExternalDisplay
        if isShutAway, !wasShutAway {
            Self.log.notice("shut with no external display, turning the display off")
            sleepDisplay()
        }
    }

    private func sleepDisplay() {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        do {
            try process.run()
        } catch {
            Self.log.error("can't turn off the display: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static var hasExternalDisplay: Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return false }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
    }
}
