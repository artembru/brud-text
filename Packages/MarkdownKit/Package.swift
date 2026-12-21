// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarkdownKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "MarkdownKit", targets: ["MarkdownKit"]),
    ],
    dependencies: [],
    targets: [
        .target(name: "MarkdownKit", dependencies: []),
        .testTarget(name: "MarkdownKitTests", dependencies: ["MarkdownKit"]),
    ]
)
