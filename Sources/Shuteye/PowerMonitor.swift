import Foundation
import IOKit.ps
import ShuteyeCore
import ShuteyeSystem

/// Watches the battery and the charger.
@MainActor
final class PowerMonitor {
    private(set) var status = PowerStatus.current() ?? .unknown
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
        if let latest = PowerStatus.current(), latest != status {
            status = latest
            onChange()
        }
    }

    private func update() {
        status = PowerStatus.current() ?? status
        onChange()
    }
}
