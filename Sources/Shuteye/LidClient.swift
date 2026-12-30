import Foundation
import ShuteyeCore
import ShuteyeSystem

/// The app's side of the conversation with the helper.
@MainActor
final class LidClient {
    private var connection: NSXPCConnection?
    /// Tells an old connection's last callback apart from the current one's.
    private var connectionID: UUID?

    /// Asks the helper to keep a shut Mac awake for a little longer. Call it repeatedly.
    ///
    /// XPC calls its handlers on its own queue, so they're marked `@Sendable` to keep them from
    /// being treated as main actor code.
    func renew(sleepsIfShutAfterwards: Bool, completion: @escaping @MainActor (LidHold) -> Void) {
        let connection = connection ?? connect()
        let finish: @Sendable (LidHold) -> Void = { hold in
            DispatchQueue.main.async { completion(hold) }
        }
        let helper = connection.remoteObjectProxyWithErrorHandler { @Sendable _ in finish(.unavailable) } as? LidHelperProtocol
        guard let helper else { return finish(.unavailable) }
        helper.keepAwakeWhenShut(sleepsIfShutAfterwards: sleepsIfShutAfterwards) { finish(LidHold(rawValue: $0) ?? .failed) }
    }

    /// Lets the Mac sleep again. The helper notices the connection closing.
    func end() {
        connection?.invalidate()
        connection = nil
    }

    private func connect() -> NSXPCConnection {
        let connection = NSXPCConnection(machServiceName: LidHelper.name, options: .privileged)
        connection.remoteObjectInterface = LidHelper.makeInterface()
        // Fails for good if the helper isn't installed, so the next renewal starts afresh.
        let id = UUID()
        connectionID = id
        connection.invalidationHandler = { @Sendable [weak self] in
            DispatchQueue.main.async {
                if let self, self.connectionID == id {
                    self.connection = nil
                }
            }
        }
        connection.resume()
        self.connection = connection
        return connection
    }
}
