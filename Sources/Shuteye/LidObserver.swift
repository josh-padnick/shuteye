import Foundation
import IOKit
import IOKit.pwr_mgt

/// Reports the lid opening and closing, and sometimes its unchanged state when power changes.
@MainActor
final class LidObserver {
    /// `kIOPMMessageClamshellStateChange`, a macro Swift can't import.
    private static let clamshellChanged: UInt32 = 0xE003_4100

    private let port = IONotificationPortCreate(kIOMainPortDefault)
    private var notifier: io_object_t = IO_OBJECT_NULL
    private let onEvent: (_ isClosed: Bool) -> Void

    init(onEvent: @escaping (_ isClosed: Bool) -> Void) {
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
            let isClosed = UInt(bitPattern: argument) & UInt(kClamshellStateBit) != 0
            MainActor.assumeIsolated {
                Unmanaged<LidObserver>.fromOpaque(context).takeUnretainedValue().onEvent(isClosed)
            }
        }
        return IOServiceAddInterestNotification(
            port, root, kIOGeneralInterest, callback, Unmanaged.passUnretained(self).toOpaque(), &notifier) == kIOReturnSuccess
    }
}
