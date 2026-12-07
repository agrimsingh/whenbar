// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WhenBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "WhenBarCore", targets: ["WhenBarCore"]),
        .executable(name: "WhenBar", targets: ["WhenBar"])
    ],
    targets: [
        .target(
            name: "WhenBarCore",
            path: "Sources/WhenBarCore"
        ),
        .executableTarget(
            name: "WhenBar",
            dependencies: ["WhenBarCore"],
            path: "Sources/WhenBar"
        ),
        .executableTarget(
            name: "WhenBarSelfTest",
            dependencies: ["WhenBarCore"],
            path: "Tests/WhenBarTests"
        )
    ]
)
