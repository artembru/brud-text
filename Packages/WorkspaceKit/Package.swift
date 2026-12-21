// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WorkspaceKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "WorkspaceKit", targets: ["WorkspaceKit"]),
    ],
    dependencies: [],
    targets: [
        .target(name: "WorkspaceKit", dependencies: []),
        .testTarget(name: "WorkspaceKitTests", dependencies: ["WorkspaceKit"]),
    ]
)
