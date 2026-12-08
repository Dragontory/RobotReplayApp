// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "OdometryCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v13),
    ],
    products: [
        .library(name: "OdometryCore", targets: ["OdometryCore"]),
        .executable(name: "OdometryDemo", targets: ["OdometryDemo"]),
    ],
    targets: [
        .target(
            name: "OdometryCore",
            resources: [
                .process("Resources"),
            ]
        ),
        .executableTarget(
            name: "OdometryDemo",
            dependencies: ["OdometryCore"]
        ),
        .testTarget(
            name: "OdometryCoreTests",
            dependencies: ["OdometryCore"]
        ),
    ]
)
