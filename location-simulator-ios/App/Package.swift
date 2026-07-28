// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LocationSim",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "LocationSimCore", targets: ["LocationSimCore"]),
    ],
    dependencies: [],
    targets: [
        // 核心定位模拟库
        .target(
            name: "LocationSimCore",
            path: "Sources/LocationSimCore"
        ),
        // 单元测试
        .testTarget(
            name: "LocationSimTests",
            dependencies: ["LocationSimCore"],
            path: "Tests/LocationSimTests"
        ),
    ]
)
