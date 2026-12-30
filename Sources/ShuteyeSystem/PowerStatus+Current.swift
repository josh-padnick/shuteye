import Foundation
import IOKit.ps
import ShuteyeCore

extension PowerStatus {
    /// Nil when macOS can't say, which is different from having no battery.
    public static func current() -> PowerStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else { return nil }
            guard details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            var percent: Int?
            if let current = details[kIOPSCurrentCapacityKey] as? Int, let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0 {
                percent = current * 100 / maximum
            }
            // Anything but a clear "plugged in", such as "Off Line", counts as on battery.
            return PowerStatus(isOnBattery: details[kIOPSPowerSourceStateKey] as? String != kIOPSACPowerValue, batteryPercent: percent)
        }
        return .pluggedIn
    }
}
