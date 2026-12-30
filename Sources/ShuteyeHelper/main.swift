import Foundation
import ShuteyeSystem

// launchd runs this as root with the installing user's ID, from a file only root can change.
guard getuid() == 0, CommandLine.arguments.count == 2, let owner = uid_t(CommandLine.arguments[1]), owner != 0 else {
    FileHandle.standardError.write(Data("ShuteyeHelper is started by launchd; see scripts/install-helper.sh\n".utf8))
    exit(64)
}

let service = LidService(owner: owner)

// Sent when the helper is updated or removed, and when the Mac shuts down.
signal(SIGTERM, SIG_IGN)
let terminated = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminated.setEventHandler {
    MainActor.assumeIsolated { service.stop() }
    exit(0)
}
terminated.resume()

let delegate = LidListener(owner: owner, service: service)
let listener = NSXPCListener(machServiceName: LidHelper.name)
listener.delegate = delegate
listener.resume()
service.start()
RunLoop.main.run()
