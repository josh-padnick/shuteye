import Foundation
import IOKit.ps
import ShuteyeCore

/// Watches the battery and the charger.
@MainActor
final class PowerMonitor {
    private(set) var status = PowerMonitor.read() ?? .unknown
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    /// Lives as long as the app does, so the callback can hold an unretained reference.
    func start() {
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue().update()
            }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    /// Catches a change whose notification never came.
    func refresh() {
        if let latest = Self.read(), latest != status {
            status = latest
            onChange()
        }
    }

    private func update() {
        status = Self.read() ?? status
        // Even with nothing new to show, macOS may have reset the lid along with the power source.
        onChange()
    }

    /// Nil when macOS can't say, which is different from having no battery.
    private static func read() -> PowerStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            var percent: Int?
            if let current = details[kIOPSCurrentCapacityKey] as? Int, let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0 {
                percent = current * 100 / maximum
            }
            return PowerStatus(isOnBattery: details[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue, batteryPercent: percent)
        }
        return .pluggedIn
    }
}
