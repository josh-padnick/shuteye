// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Shuteye",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure, AppKit-free logic: the sleep modes, when they pause, and the persisted
        // preferences. Everything here is unit tested.
        .target(name: "ShuteyeCore"),
        // The menu bar app itself: power control, the lid and battery watchers, and the menu.
        .executableTarget(name: "Shuteye", dependencies: ["ShuteyeCore"]),
        .testTarget(name: "ShuteyeCoreTests", dependencies: ["ShuteyeCore"]),
    ]
)
