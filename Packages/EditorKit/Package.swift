// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EditorKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "EditorKit", targets: ["EditorKit"]),
        .executable(name: "EditorBenchmarks", targets: ["EditorBenchmarks"]),
    ],
    dependencies: [
        .package(path: "../ThemeKit"),
        .package(path: "../MarkdownKit"),
    ],
    targets: [
        .target(
            name: "EditorKit",
            dependencies: [
                "ThemeKit",
                "MarkdownKit",
            ]
        ),
        .executableTarget(name: "EditorBenchmarks", dependencies: ["EditorKit", "ThemeKit"]),
        .testTarget(name: "EditorKitTests", dependencies: ["EditorKit"]),
    ]
)
