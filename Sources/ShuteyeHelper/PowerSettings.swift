import Foundation

/// The two things the helper does as root, both through `/usr/bin/pmset`, which System Integrity
/// Protection keeps from being replaced.
enum PowerSettings {
    private static let path = "/usr/bin/pmset"
    private static let timeout: TimeInterval = 2

    /// Asks for all sleep to be turned off or back on. It reaches the kernel a moment later, so
    /// `PowerRoot.isSleepDisabled` is what says whether it worked.
    static func setSleepDisabled(_ isDisabled: Bool) -> Bool {
        pmset(["-a", "disablesleep", isDisabled ? "1" : "0"])
    }

    static func sleepNow() -> Bool {
        pmset(["sleepnow"])
    }

    /// Waits without running the run loop, as `Process` would, so nothing else happens midway, and
    /// gives up on a hung pmset so the helper can't be stuck with it.
    private static func pmset(_ arguments: [String]) -> Bool {
        let argv = ([path] + arguments).map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        let environment: [UnsafeMutablePointer<CChar>?] = [nil]

        // The helper ignores SIGTERM to handle it itself; pmset shouldn't inherit that.
        var attributes: posix_spawnattr_t?
        guard posix_spawnattr_init(&attributes) == 0 else { return false }
        defer { posix_spawnattr_destroy(&attributes) }
        var defaults = sigset_t()
        sigemptyset(&defaults)
        sigaddset(&defaults, SIGTERM)
        guard posix_spawnattr_setsigdefault(&attributes, &defaults) == 0,
            posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSIGDEF)) == 0
        else { return false }

        var pid: pid_t = 0
        guard posix_spawn(&pid, path, nil, &attributes, argv, environment) == 0 else { return false }
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        var status: Int32 = 0
        while true {
            let result = waitpid(pid, &status, WNOHANG)
            if result == pid {
                return status == 0
            }
            if result == -1, errno != EINTR {
                return false
            }
            if ProcessInfo.processInfo.systemUptime > deadline {
                kill(pid, SIGKILL)
                waitpid(pid, &status, 0)
                return false
            }
            usleep(10_000)
        }
    }
}
