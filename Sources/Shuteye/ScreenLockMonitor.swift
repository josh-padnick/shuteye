import AppKit
import ShuteyeCore

/// Knows how soon the Mac locks. macOS doesn't announce changes, so call `refresh()` before
/// showing it.
@MainActor
final class ScreenLockMonitor {
    private(set) var lock: ScreenLock?
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func refresh() {
        let process = Process()
        // It reports through NSLog, which goes to standard error.
        let output = Pipe()
        process.executableURL = URL(filePath: "/usr/sbin/sysadminctl")
        process.arguments = ["-screenLock", "status"]
        process.currentDirectoryURL = URL(filePath: "/")
        process.standardError = output
        process.standardOutput = FileHandle.nullDevice
        process.terminationHandler = { @Sendable [weak self] _ in
            let status = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            DispatchQueue.main.async { self?.update(ScreenLock(status: status)) }
        }
        try? process.run()
    }

    static func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension")!)
    }

    private func update(_ latest: ScreenLock?) {
        guard latest != lock else { return }
        lock = latest
        onChange()
    }
}
