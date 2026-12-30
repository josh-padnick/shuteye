import Foundation
import ShuteyeCore
import ShuteyeSystem

/// Accepts connections from the one user who installed the helper.
final class LidListener: NSObject, NSXPCListenerDelegate {
    private let owner: uid_t
    private let service: LidService

    init(owner: uid_t, service: LidService) {
        self.owner = owner
        self.service = service
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard connection.effectiveUserIdentifier == owner else { return false }
        let client = UUID()
        let service = service
        connection.exportedInterface = LidHelper.makeInterface()
        connection.exportedObject = LidSession(client: client, service: service)
        // Also called when the app quits or crashes.
        connection.invalidationHandler = {
            DispatchQueue.main.async { service.end(by: client) }
        }
        connection.resume()
        return true
    }
}

/// One connection's view of the service.
private final class LidSession: NSObject, LidHelperProtocol, Sendable {
    private let client: UUID
    private let service: LidService

    init(client: UUID, service: LidService) {
        self.client = client
        self.service = service
    }

    func keepAwakeWhenShut(sleepsIfShutAfterwards: Bool, reply: @escaping @Sendable (Int) -> Void) {
        DispatchQueue.main.async { [client, service] in
            reply(service.renew(by: client, sleepsIfShut: sleepsIfShutAfterwards).rawValue)
        }
    }
}
