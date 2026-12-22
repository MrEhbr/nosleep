// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "NoSleep",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "NoSleepCore"),
        .executableTarget(name: "NoSleep", dependencies: ["NoSleepCore"]),
        .testTarget(name: "NoSleepCoreTests", dependencies: ["NoSleepCore"]),
    ]
)
