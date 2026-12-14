// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "MacStetho",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "MacStethoCore"),
        .testTarget(name: "MacStethoCoreTests", dependencies: ["MacStethoCore"]),
        .target(name: "MacStethoSettings", dependencies: ["MacStethoCore"]),
        .testTarget(name: "MacStethoSettingsTests", dependencies: ["MacStethoSettings"]),
        .target(name: "DiskSpaceCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "DiskSpaceCheckTests", dependencies: ["DiskSpaceCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "MacStethoEngine", dependencies: ["MacStethoCore"]),
        .testTarget(name: "MacStethoEngineTests", dependencies: ["MacStethoEngine", "MacStethoCore"]),
        .target(name: "MacStethoSystem", dependencies: ["MacStethoCore"]),
    ]
)
