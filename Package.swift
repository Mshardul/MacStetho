// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "MacStetho",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "MacStethoCore"),
        .testTarget(name: "MacStethoCoreTests", dependencies: ["MacStethoCore"]),
        .target(name: "MacStethoSettings", dependencies: ["MacStethoCore"]),
        .testTarget(name: "MacStethoSettingsTests", dependencies: ["MacStethoSettings", "MacStethoCore"]),
        .target(name: "DiskSpaceCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "DiskSpaceCheckTests", dependencies: ["DiskSpaceCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "ProcessorCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "ProcessorCheckTests",
            dependencies: ["ProcessorCheck", "MacStethoCore", "MacStethoSettings", "MacStethoEngine"]),
        .target(name: "MemoryCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "MemoryCheckTests", dependencies: ["MemoryCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "MacStethoHistory", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "MacStethoHistoryTests",
            dependencies: ["MacStethoHistory", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "MacStethoEngine", dependencies: ["MacStethoCore"]),
        .testTarget(name: "MacStethoEngineTests", dependencies: ["MacStethoEngine", "MacStethoCore"]),
        .target(name: "MacStethoSystem", dependencies: ["MacStethoCore", "MacStethoHistory"]),
        .target(
            name: "MacStethoScreens",
            dependencies: ["MacStethoCore", "MacStethoSettings", "MacStethoEngine", "MacStethoHistory"]),
        .testTarget(
            name: "MacStethoScreensTests",
            dependencies: ["MacStethoScreens", "MacStethoCore", "MacStethoSettings", "MacStethoHistory"]),
        .target(name: "MacStethoUI", dependencies: ["MacStethoCore", "MacStethoScreens"]),
        .testTarget(name: "MacStethoUITests", dependencies: ["MacStethoUI", "MacStethoScreens", "MacStethoCore"]),
        .executableTarget(
            name: "MacStethoApp",
            dependencies: [
                "DiskSpaceCheck", "MacStethoScreens", "MacStethoSettings", "MacStethoSystem", "MacStethoUI",
                "ProcessorCheck", "MemoryCheck", "MacStethoHistory",
            ]),
    ]
)
