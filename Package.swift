// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "MacKitCore", targets: ["MacKitCore"]),
        .executable(name: "MacKit", targets: ["MacKitApp"]),
    ],
    targets: [
        .target(name: "MacKitCore"),
        .target(name: "SystemTools", swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "PortMonitor", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "PortMonitorTests", dependencies: ["PortMonitor"]),
        .executableTarget(
            name: "MacKitApp",
            dependencies: ["MacKitCore", "SystemTools", "PortMonitor"],
            exclude: ["Resources"]
        ),
        .testTarget(
            name: "MacKitCoreTests",
            dependencies: ["MacKitCore"]
        ),
        .testTarget(
            name: "MacKitAppTests",
            dependencies: ["MacKitApp"]
        ),
    ]
)
