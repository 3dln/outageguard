// swift-tools-version: 5.9
// Repository: https://github.com/3dln/outageguard
import PackageDescription

let package = Package(
    name: "OutageGuard",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "OutageGuardCore", targets: ["OutageGuardCore"]),
        .library(name: "OutageGuardMacOS", targets: ["OutageGuardMacOS"]),
        .executable(name: "OutageGuard", targets: ["OutageGuardApp"])
    ],
    targets: [
        .target(
            name: "OutageGuardCore",
            path: "Sources/OutageGuardCore"
        ),
        .target(
            name: "OutageGuardMacOS",
            dependencies: ["OutageGuardCore"],
            path: "Sources/OutageGuardMacOS"
        ),
        .executableTarget(
            name: "OutageGuardApp",
            dependencies: ["OutageGuardCore", "OutageGuardMacOS"],
            path: "Sources/OutageGuardApp",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "OutageGuardCoreTests",
            dependencies: ["OutageGuardCore"],
            path: "Tests/OutageGuardCoreTests"
        )
    ]
)
