// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Shuteye",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic the helper relies on: the lid lease and when it's unsafe. Kept apart from the
        // app's, so that changing the app doesn't change the helper, which needs an administrator
        // password to install.
        .target(name: "ShuteyeLid"),
        // Pure, AppKit-free logic for the app: the sleep modes, when they pause, the lock warning,
        // versions and the persisted preferences.
        .target(name: "ShuteyeCore", dependencies: ["ShuteyeLid"]),
        // What the app and its helper both need from macOS, and how they talk to each other.
        .target(name: "ShuteyeSystem", dependencies: ["ShuteyeLid"]),
        // The menu bar app itself: idle sleep, the display, the watchers and the menu.
        .executableTarget(name: "Shuteye", dependencies: ["ShuteyeCore", "ShuteyeLid", "ShuteyeSystem"]),
        // Runs as root and does one thing: turns `pmset disablesleep` on while the app asks for it.
        .executableTarget(name: "ShuteyeHelper", dependencies: ["ShuteyeLid", "ShuteyeSystem"]),
        .testTarget(name: "ShuteyeCoreTests", dependencies: ["ShuteyeCore", "ShuteyeLid"]),
    ]
)
