import Foundation
import IOKit
import IOKit.pwr_mgt

/// Facts published by `IOPMrootDomain`, macOS's power management root.
public enum PowerRoot {
    /// Whether the lid is closed right now. False on a Mac without one.
    public static var isLidClosed: Bool { flag(kAppleClamshellStateKey) ?? false }

    /// Whether `pmset disablesleep` is in effect. Nil if macOS doesn't say.
    public static var isSleepDisabled: Bool? { flag("SleepDisabled") }

    private static func flag(_ key: String) -> Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, key as CFString, nil, 0)?.takeRetainedValue() as? Bool
    }
}
