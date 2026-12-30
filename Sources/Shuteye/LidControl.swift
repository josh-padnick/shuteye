import Foundation
import IOKit
import IOKit.pwr_mgt

/// macOS's power management root, which decides what closing the lid does.
///
/// The lid switch, `kPMSetClamshellSleepState`, is the one macOS's own power daemon uses when an
/// external display is connected. It's declared in the SDK but not documented. It needs no
/// administrator access, and unlike `pmset disablesleep` it leaves every other reason to sleep
/// working: the Apple menu, a critically low battery and overheating.
@MainActor
final class LidControl {
    private let connection: io_connect_t

    init() {
        connection = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
    }

    /// Sets whether macOS ignores the lid closing. The setting stays until something changes it,
    /// even after this process exits. Turning it off while the lid is closed sleeps the Mac.
    func setIgnoresLid(_ ignores: Bool) -> Bool {
        guard connection != IO_OBJECT_NULL else { return false }
        var value: UInt64 = ignores ? 1 : 0
        return IOConnectCallScalarMethod(connection, UInt32(kPMSetClamshellSleepState), &value, 1, nil, nil) == kIOReturnSuccess
    }
}

extension LidControl {
    /// Whether the lid is closed right now. False on a Mac without one.
    static var isLidClosed: Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != IO_OBJECT_NULL else { return false }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, kAppleClamshellStateKey as CFString, nil, 0)?.takeRetainedValue() as? Bool ?? false
    }
}

/// Reports the lid opening and closing.
@MainActor
final class LidObserver {
    struct Event: Equatable {
        var isClosed: Bool
        /// Whether macOS is about to sleep because the lid is closed.
        var causesSleep: Bool
    }

    /// `kIOPMMessageClamshellStateChange`, a macro Swift can't import.
    private static let clamshellChanged: UInt32 = 0xE003_4100

    private let port = IONotificationPortCreate(kIOMainPortDefault)
    private var notifier: io_object_t = IO_OBJECT_NULL
    private let onEvent: (Event) -> Void

    init(onEvent: @escaping (Event) -> Void) {
        self.onEvent = onEvent
    }

    /// Lives as long as the app does, so the callback can hold an unretained reference.
    func start() -> Bool {
        guard let port else { return false }
        IONotificationPortSetDispatchQueue(port, .main)
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != IO_OBJECT_NULL else { return false }
        defer { IOObjectRelease(root) }
        let callback: IOServiceInterestCallback = { context, _, message, argument in
            guard let context, message == LidObserver.clamshellChanged else { return }
            let bits = UInt(bitPattern: argument)
            MainActor.assumeIsolated {
                Unmanaged<LidObserver>.fromOpaque(context).takeUnretainedValue().onEvent(
                    Event(isClosed: bits & UInt(kClamshellStateBit) != 0, causesSleep: bits & UInt(kClamshellSleepBit) != 0))
            }
        }
        return IOServiceAddInterestNotification(
            port, root, kIOGeneralInterest, callback, Unmanaged.passUnretained(self).toOpaque(), &notifier) == kIOReturnSuccess
    }
}
