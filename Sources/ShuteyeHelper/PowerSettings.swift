import Foundation
import ShuteyeSystem

/// The two things the helper does as root, both through `/usr/bin/pmset`, which System Integrity
/// Protection keeps from being replaced.
enum PowerSettings {
    /// Turns all sleep off or back on, and reports whether macOS really did it.
    static func setSleepDisabled(_ isDisabled: Bool) -> Bool {
        guard pmset(["-a", "disablesleep", isDisabled ? "1" : "0"]) else { return false }
        // The setting reaches the kernel a moment after pmset exits.
        for _ in 0..<40 {
            if PowerRoot.isSleepDisabled == isDisabled {
                return true
            }
            usleep(50_000)
        }
        return false
    }

    static func sleepNow() -> Bool {
        pmset(["sleepnow"])
    }

    /// Waits without running the run loop, as `Process` would, so nothing else happens midway.
    private static func pmset(_ arguments: [String]) -> Bool {
        let path = "/usr/bin/pmset"
        let argv = ([path] + arguments).map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        let environment: [UnsafeMutablePointer<CChar>?] = [nil]
        var pid: pid_t = 0
        guard posix_spawn(&pid, path, nil, nil, argv, environment) == 0 else { return false }
        var status: Int32 = 0
        while waitpid(pid, &status, 0) == -1 {
            guard errno == EINTR else { return false }
        }
        return status == 0
    }
}
