// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "AgentBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "AgentBar", targets: ["AgentBar"]),
        .executable(name: "agentbar-hook", targets: ["agentbar-hook"]),
    ],
    targets: [
        // Pure Foundation/Darwin. No AppKit, so the hook binary stays tiny and fast.
        .target(name: "AgentBarCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(
            name: "AgentBar",
            dependencies: ["AgentBarCore"],
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [.linkedFramework("Carbon")]
        ),
        .executableTarget(
            name: "agentbar-hook",
            dependencies: ["AgentBarCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "AgentBarCoreTests",
            dependencies: ["AgentBarCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
