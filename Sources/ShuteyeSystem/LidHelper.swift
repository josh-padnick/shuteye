import Foundation

/// What the app can ask of the helper: one request, which only ever keeps the Mac awake for a
/// little longer. Closing the connection ends it.
@objc public protocol LidHelperProtocol {
    /// Replies with a `LidHold` raw value.
    func keepAwakeWhenShut(sleepsIfShutAfterwards: Bool, reply: @escaping @Sendable (Int) -> Void)
}

public enum LidHelper {
    public static let name = "app.shuteye.helper"

    public static func makeInterface() -> NSXPCInterface {
        NSXPCInterface(with: LidHelperProtocol.self)
    }
}
