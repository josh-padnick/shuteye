// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Shuteye",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure, AppKit-free logic: the sleep modes, when they pause, the lid lease and the
        // persisted preferences. Everything here is unit tested.
        .target(name: "ShuteyeCore"),
        // What the app and its helper both need from macOS, and how they talk to each other.
        .target(name: "ShuteyeSystem", dependencies: ["ShuteyeCore"]),
        // The menu bar app itself: idle sleep, the display, the watchers and the menu.
        .executableTarget(name: "Shuteye", dependencies: ["ShuteyeCore", "ShuteyeSystem"]),
        // Runs as root and does one thing: turns `pmset disablesleep` on while the app asks for it.
        .executableTarget(name: "ShuteyeHelper", dependencies: ["ShuteyeCore", "ShuteyeSystem"]),
        .testTarget(name: "ShuteyeCoreTests", dependencies: ["ShuteyeCore"]),
    ]
)
