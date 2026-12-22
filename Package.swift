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
        .target(name: "DeveloperLeftoversCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "DeveloperLeftoversCheckTests",
            dependencies: ["DeveloperLeftoversCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "ProcessorCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "ProcessorCheckTests",
            dependencies: ["ProcessorCheck", "MacStethoCore", "MacStethoSettings", "MacStethoEngine"]),
        .target(name: "MemoryCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "MemoryCheckTests", dependencies: ["MemoryCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "BatteryCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "BatteryCheckTests", dependencies: ["BatteryCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "NetworkCheck", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "NetworkCheckTests", dependencies: ["NetworkCheck", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "MacStethoHistory", dependencies: ["MacStethoCore", "MacStethoSettings"]),
        .testTarget(
            name: "MacStethoHistoryTests",
            dependencies: ["MacStethoHistory", "MacStethoCore", "MacStethoSettings"]),
        .target(name: "MacStethoTreatment", dependencies: ["MacStethoCore", "MacStethoHistory"]),
        .testTarget(
            name: "MacStethoTreatmentTests",
            dependencies: ["MacStethoTreatment", "MacStethoCore", "MacStethoHistory"]),
        .target(
            name: "MacStethoCollector",
            dependencies: ["MacStethoCore", "MacStethoSettings", "MacStethoHistory", "NetworkCheck"]),
        .testTarget(
            name: "MacStethoCollectorTests",
            dependencies: [
                "MacStethoCollector", "MacStethoCore", "MacStethoSettings", "MacStethoHistory", "ProcessorCheck",
                "MemoryCheck", "DiskSpaceCheck", "BatteryCheck", "NetworkCheck",
            ]),
        .target(name: "MacStethoEngine", dependencies: ["MacStethoCore"]),
        .testTarget(name: "MacStethoEngineTests", dependencies: ["MacStethoEngine", "MacStethoCore"]),
        .target(
            name: "MacStethoSystem",
            dependencies: [
                "MacStethoCore", "MacStethoHistory", "MacStethoCollector", "DeveloperLeftoversCheck",
                "MacStethoTreatment",
            ]),
        .testTarget(
            name: "MacStethoSystemTests",
            dependencies: ["MacStethoSystem", "MacStethoCore", "DeveloperLeftoversCheck", "MacStethoTreatment"]),
        .target(
            name: "MacStethoScreens",
            dependencies: [
                "MacStethoCore", "MacStethoSettings", "MacStethoEngine", "MacStethoHistory", "MacStethoCollector",
                "NetworkCheck", "MacStethoTreatment",
            ]),
        .testTarget(
            name: "MacStethoScreensTests",
            dependencies: [
                "MacStethoScreens", "MacStethoCore", "MacStethoSettings", "MacStethoHistory", "MacStethoCollector",
                "BatteryCheck", "NetworkCheck", "MacStethoTreatment",
            ]),
        .target(name: "MacStethoUI", dependencies: ["MacStethoCore", "MacStethoScreens"]),
        .testTarget(
            name: "MacStethoUITests",
            dependencies: ["MacStethoUI", "MacStethoScreens", "MacStethoCore", "MacStethoTreatment"]),
        .executableTarget(
            name: "MacStethoApp",
            dependencies: [
                "DiskSpaceCheck", "MacStethoScreens", "MacStethoSettings", "MacStethoSystem", "MacStethoUI",
                "ProcessorCheck", "MemoryCheck", "BatteryCheck", "MacStethoHistory", "MacStethoCollector",
                "MacStethoCore", "DeveloperLeftoversCheck", "MacStethoTreatment",
            ]),
    ]
)
