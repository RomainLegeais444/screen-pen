// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ScreenPen",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "ScreenPen",
            path: "Sources/ScreenPen",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "ScreenPenTests",
            dependencies: ["ScreenPen"],
            path: "Tests/ScreenPenTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
