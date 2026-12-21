// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ThemeKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ThemeKit", targets: ["ThemeKit"]),
    ],
    dependencies: [],
    targets: [
        .target(name: "ThemeKit", dependencies: []),
        .testTarget(name: "ThemeKitTests", dependencies: ["ThemeKit"]),
    ]
)
